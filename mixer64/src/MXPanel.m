// Settings model, Router / Settings / About pages, channel order blocks and the device window.
// Rebuilt from the i386 panel 1.1.4 (see NOTE.md). Nothing here talks to the card.
#import "MXPanel.h"
#import "MXCard.h"
#import <sys/sysctl.h>
BOOL MXResolveOutlet(Class cls, SEL c);
static void *kCtx = &kCtx;
NSArray *MXSourceKeys(void) { return @[@"sampleRate", @"opticalPortBMode", @"activeInputsAnalog", @"activeInputsCoaxSPDIF", @"activeInputsOpticalPortA", @"activeInputsOpticalPortB", @"activeSoftwareReturns"]; }
static void touch(id o, NSArray *keys) { for (NSString *k in keys) { [o willChangeValueForKey:k]; [o didChangeValueForKey:k]; } }
static NSString *loc(NSString *k) { return [MXResourceBundle localizedStringForKey:k value:@"" table:nil]; }

#pragma mark model
@implementation MXDevice { NSDictionary *_factorySettings; }
- (NSDictionary *)factorySettings { return _factorySettings; }
- (instancetype)initWithModel:(NSString *)n {
    if (!(self = [super init])) return nil; NSString *(^path)(NSString *) = ^(NSString *f) { return [MXResourceBundle pathForResource:f ofType:@"plist" inDirectory:@"Devices"]; };
    _constants = [NSDictionary dictionaryWithContentsOfFile:path(n)]; NSDictionary *f = [NSDictionary dictionaryWithContentsOfFile:path([n stringByAppendingString:@" factory settings"])];
    if (!_constants || !f) return nil; _factorySettings = f; _syncLocked = YES; _settings = CFBridgingRelease(CFPropertyListCreateDeepCopy(NULL, (CFPropertyListRef)f, kCFPropertyListMutableContainers));
    for (NSMutableDictionary *m in [self groups]) for (NSString *k in m.allKeys) [m addObserver:self forKeyPath:k options:NSKeyValueObservingOptionOld | NSKeyValueObservingOptionNew context:kCtx];
    return self;
}
- (NSArray *)groups { return [_settings[@"channelPairs"] arrayByAddingObjectsFromArray:@[_settings[@"masterMixPair"], _settings[@"generalSettings"]]]; }
- (void)changeKey:(NSString *)k of:(id)o to:(id)v { [o setValue:v forKey:k]; }
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {
    if (x != kCtx) { [super observeValueForKeyPath:k ofObject:o change:c context:x]; return; } id old = c[NSKeyValueChangeOldKey]; if ([old isEqual:c[NSKeyValueChangeNewKey]]) return;
    if (self.settingChanged) self.settingChanged(k);
    if (self.undoManager) { [self.undoManager setActionName:loc(@"Settings Change")]; [[self.undoManager prepareWithInvocationTarget:self] changeKey:k of:o to:old]; }
    if (self.preferencePath) { [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(savePersistentSettings) object:nil]; [self performSelector:@selector(savePersistentSettings) withObject:nil afterDelay:2.125]; }
}
- (void)savePersistentSettings {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(savePersistentSettings) object:nil]; if (!self.preferencePath) return;
    [NSFileManager.defaultManager createDirectoryAtPath:self.preferencePath.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    if (![self.settings writeToFile:self.preferencePath atomically:YES]) NSLog(@"cannot save settings to %@", self.preferencePath);
}
- (void)loadPersistentSettings { NSDictionary *d = self.preferencePath ? [NSDictionary dictionaryWithContentsOfFile:self.preferencePath] : nil; if (d) [self loadSettings:d]; }
// Copies only keys we already have, with the same kind of value, so a damaged file cannot break the panel.
static void merge(NSMutableDictionary *to, id from) {
    if (![from isKindOfClass:NSDictionary.class]) return;
    for (NSString *k in to.allKeys) { id v = from[k], o = to[k]; Class c = [o isKindOfClass:NSNumber.class] ? NSNumber.class : [o isKindOfClass:NSString.class] ? NSString.class : NSArray.class; if (![v isKindOfClass:c] || [v isEqual:o]) continue;
        if (c == NSArray.class && ![[NSCountedSet setWithArray:v] isEqual:[NSCountedSet setWithArray:o]]) continue; [to setValue:[v copy] forKey:k]; }
}
- (void)loadSettings:(NSDictionary *)d {
    [self.undoManager beginUndoGrouping]; NSArray *p = d[@"channelPairs"], *mine = self.settings[@"channelPairs"];
    if ([p isKindOfClass:NSArray.class]) for (NSUInteger i = 0; i < MIN(p.count, mine.count); i++) { if ([p[i] isKindOfClass:NSDictionary.class]) [mine[i] setValue:@0 forKey:@"link"]; merge(mine[i], p[i]); } // unlinked while loading: both sides come from the file
    merge(self.settings[@"masterMixPair"], d[@"masterMixPair"]); merge(self.general, d[@"generalSettings"]); [self.undoManager endUndoGrouping];
}
- (NSMutableDictionary *)general { return self.settings[@"generalSettings"]; }
- (id)valueForUndefinedKey:(NSString *)k { return self.constants[k]; }
// Source pairs: 0 none, 1-4 analog, 5-8 ADAT A, 9-12 ADAT B, 13 coax, 14 S/PDIF on port B, 15-27 software returns, 28-34 Aux, 35 mixer.
// 12-bit peak in the upper half of the word. With "meters post fader" the first 18 also follow level and mute.
- (int)peakInWords:(NSData *)w atIndex:(int)i {
    if (i < 0 || w.length < 4 * (i + 1u)) return -64; uint32_t x = OSReadBigInt32(w.bytes, 4 * i) >> 16; int v = x ? MAX(-64, (int)ceil(20 * log10(x / 4095.0f))) : -64;
    NSDictionary *g = self.general; if (i > 17 || [g[@"metersPostFader"] intValue] <= 0) return v;
    NSArray *pairs = self.settings[@"channelPairs"]; BOOL any = NO; for (NSDictionary *p in pairs) any |= [p[@"soloL"] boolValue] || [p[@"soloR"] boolValue]; NSString *s = i & 1 ? @"R" : @"L"; id (^get)(NSDictionary *, NSString *) = ^id(NSDictionary *p, NSString *k) { return p[[k stringByAppendingString:s]]; };
    if (any && ![get(pairs[i / 2], @"solo") boolValue]) return -64;
    BOOL out = i >= [self.constants[@"firstOutputPeakMeterIndex"] intValue]; NSDictionary *p = out ? self.settings[@"masterMixPair"] : pairs[i / 2]; float gain[2] = {0, 0}; if (!out) MXPanGains([get(p, @"pan") intValue], &gain[0], &gain[1]);
    return [get(p, @"mute") boolValue] ? -64 : MAX(-64, (int)MIN(0, v + [get(p, @"level") floatValue] + gain[i & 1]));
}
- (BOOL)isValidMixPointPair:(int)i { return [self isValidMixPointPair:i forRate:[self.general[@"sampleRate"] intValue]]; }
- (BOOL)isValidMixPointPair:(int)i forRate:(int)rate {
    NSDictionary *g = self.general; int sw = [g[@"activeSoftwareReturns"] intValue]; BOOL r96 = rate <= 96000, r48 = rate <= 48000, b = [g[@"activeInputsOpticalPortB"] boolValue], spdif = [g[@"opticalPortBMode"] boolValue];
    BOOL (^adat)(int) = ^BOOL(int k) { return k == 0 || (k == 1 ? r96 : r48); };
    if (i < 0 || i > 35) return NO; if (i == 0) return YES;
    if (i <= 4) return [g[@"activeInputsAnalog"] boolValue];
    if (i <= 8) return [g[@"activeInputsOpticalPortA"] boolValue] && adat(i - 5);
    if (i <= 12) return b && !spdif && adat(i - 9);
    if (i == 13) return [g[@"activeInputsCoaxSPDIF"] boolValue];
    if (i == 14) return b && spdif;
    if (i <= 27) { int k = i - 15; return k == 0 || (sw > 2 * k && (k < 7 || (k < 9 ? r96 : r48))); }
    return i == 28 || i == 35 || r96;
}
@end
@interface MXDisplayNameForSampleRateTransformer : NSValueTransformer @end
@implementation MXDisplayNameForSampleRateTransformer
+ (BOOL)allowsReverseTransformation { return YES; }
- (id)map:(id)v with:(id (^)(id))f { if (![v isKindOfClass:NSArray.class]) return v ? f(v) : nil; NSMutableArray *a = [NSMutableArray array]; for (id x in v) [a addObject:f(x)]; return a; }
- (id)transformedValue:(id)v { return [self map:v with:^id(id x) { int r = [x intValue], d = r % 1000 / 100; return d ? [NSString stringWithFormat:@"%d.%d kHz", r / 1000, d] : [NSString stringWithFormat:@"%d kHz", r / 1000]; }]; }
- (id)reverseTransformedValue:(id)v { return [self map:v with:^id(id x) { return @((int)lround([x doubleValue] * 1000)); }]; }
@end

#pragma mark channel order
@class MXChannelReorderingView;
@interface MXChannelBlockView : NSView { @public NSTextField *text; NSImageView *icon; } @property (nonatomic, weak) MXChannelReorderingView *owner; @property (nonatomic, copy) NSString *label; @property (nonatomic) int portIndex, channelCount; @end
@interface MXChannelReorderingView : NSView { NSMutableArray<MXChannelBlockView *> *blocks; MXChannelBlockView *dragged; CGFloat lastX; id order; NSString *orderPath; }
- (void)startDragging:(MXChannelBlockView *)b;
@end
@implementation MXChannelBlockView
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r])) return nil; CGFloat cx = NSMidX(self.bounds), cy = NSMidY(self.bounds);
    text = [[NSTextField alloc] initWithFrame:NSMakeRect(0, cy - 21 + 34, r.size.width, 42)]; text.alignment = NSTextAlignmentCenter; text.editable = text.selectable = text.drawsBackground = text.bordered = NO; text.enabled = NO; text.textColor = NSColor.whiteColor; text.font = NSFont.controlThemeFont;
    icon = [[NSImageView alloc] initWithFrame:NSMakeRect(cx - 34, 14, 68, 68)]; icon.enabled = NO; [self addSubview:text]; [self addSubview:icon]; return self;
}
- (void)drawRect:(NSRect)x { int g[3] = {27, 117, 51}; for (int i = 0; i < 3; i++) { [MXWhite(g[i]) set]; [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, i, i) xRadius:12 yRadius:12] fill]; } }
- (NSView *)hitTest:(NSPoint)p { return NSPointInRect(p, self.frame) ? self : nil; }
- (void)setChannelCount:(int)n { _channelCount = n; icon.animator.alphaValue = n ? 1 : .4; }
- (void)mouseDown:(NSEvent *)e { [self.owner startDragging:self]; }
@end
@implementation MXChannelReorderingView
- (CGFloat)gap { return blocks.count ? (self.bounds.size.width - 118. * blocks.count) / blocks.count : 0; }
- (void)tile:(BOOL)animate { CGFloat x = 33, g = [self gap]; for (MXChannelBlockView *b in blocks) { NSPoint p = NSMakePoint(x, 0); if (b != dragged) { if (animate) [b.animator setFrameOrigin:p]; else [b setFrameOrigin:p]; } x += 118 + g; } self.needsDisplay = YES; }
- (void)retext { int c = 1; for (MXChannelBlockView *b in blocks) { int n = b.channelCount; NSString *s = n > 0 ? [NSString stringWithFormat:@"%@\nch. %d - %d", b.label, c, c + n - 1] : [NSString stringWithFormat:@"%@\ndisabled", b.label]; c += n; b->text.attributedStringValue = [s themePopUpLabelAttributedStringWithStyle:n ? 0 : MXStyleDisabled]; } }
- (void)setBlockDescriptions:(NSArray *)a {
    for (NSView *b in blocks) [b removeFromSuperview]; blocks = [NSMutableArray array];
    for (NSDictionary *d in a) { MXChannelBlockView *b = [[MXChannelBlockView alloc] initWithFrame:NSMakeRect(0, 0, 118, 118)]; b.owner = self; b.label = d[@"label"]; b.portIndex = [d[@"portIndex"] intValue]; b->icon.image = [MXResourceBundle imageForResource:d[@"icon"]]; b.channelCount = [d[@"channelCount"] intValue]; [blocks addObject:b]; [self addSubview:b]; }
    [self retext]; [self tile:NO];
}
- (void)setChannelCount:(int)n forPortIndex:(int)p { for (MXChannelBlockView *b in blocks) if (b.portIndex == p) b.channelCount = n; [self retext]; }
- (void)bindOrder:(id)o path:(NSString *)p { order = o; orderPath = p; [o addObserver:self forKeyPath:p options:NSKeyValueObservingOptionInitial context:kCtx]; }
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)ch context:(void *)c {
    if (c != kCtx) { [super observeValueForKeyPath:k ofObject:o change:ch context:c]; return; } NSArray *a = [order valueForKeyPath:orderPath];
    if ([a isKindOfClass:NSArray.class]) [blocks sortUsingComparator:^NSComparisonResult(MXChannelBlockView *x, MXChannelBlockView *y) { return [@([a indexOfObject:@(x.portIndex)]) compare:@([a indexOfObject:@(y.portIndex)])]; }]; [self retext]; [self tile:NO];
}
- (void)startDragging:(MXChannelBlockView *)b {
    [b removeFromSuperview]; [self addSubview:b]; dragged = b; lastX = NSApp.currentEvent.locationInWindow.x; NSArray *was = blocks.copy;
    for (;;) {
        NSEvent *e = [self.window nextEventMatchingMask:NSEventMaskLeftMouseUp | NSEventMaskLeftMouseDragged]; if (!e || e.type == NSEventTypeLeftMouseUp) break;
        CGFloat x = e.locationInWindow.x; NSRect f = b.frame; f.origin.x = MAX(0, MIN(self.bounds.size.width - 118, f.origin.x + x - lastX)); lastX = x; b.frame = f;
        int n = (int)blocks.count, to = MAX(0, MIN(n - 1, (int)([self convertPoint:e.locationInWindow fromView:nil].x / (self.bounds.size.width / n)))), from = (int)[blocks indexOfObject:b];
        if (to != from) { [blocks exchangeObjectAtIndex:to withObjectAtIndex:from]; [self retext]; [self tile:YES]; }
    }
    dragged = nil; [self tile:YES]; if ([was isEqual:blocks] || !order) return;
    NSMutableArray *a = [NSMutableArray array]; for (MXChannelBlockView *v in blocks) [a addObject:@(v.portIndex)]; [order setValue:a forKeyPath:orderPath];
}
- (void)drawRect:(NSRect)r {
    CGFloat x = 33, g = [self gap];
    for (int i = 0; i < (int)blocks.count; i++, x += 118 + g) {
        [MXWhite(86) set]; NSRectFill(NSMakeRect(x - 22.5, 59, 1, 39)); NSRectFill(NSMakeRect(x - 22.5, 58, 22, 1));
        NSRect n = NSMakeRect(x - 33, 97, 21, 21); MXGroupBackground(n, 4); NSAttributedString *t = [[NSString stringWithFormat:@"%u", i + 1] themeControlTitleAttributedString];
        [t drawAtPoint:NSMakePoint(NSMidX(n) - t.size.width * .5, NSMidY(n) - t.size.height * .5)]; MXGroupBackground(NSMakeRect(x, 0, 118, 118), 12);
    }
}
@end

#pragma mark router
@interface MXMenuButton : NSPopUpButton @property (nonatomic) BOOL selectionIsInvalid; @end
@interface MXRouterController : MXTabItemController @end
@implementation MXRouterController
- (int)sampleRate { return [self.device.general[@"sampleRate"] intValue]; }
- (BOOL)isPortBSPDIF { return [self.device.general[@"opticalPortBMode"] intValue] > 0; }
- (id)subtextForADATPopUp34 { return self.sampleRate > 96000 ? @"not available above 96 kHz" : @""; }
- (id)subtextForADATPopUp5678 { return self.sampleRate > 48000 ? @"not available above 48 kHz" : @""; }
- (BOOL)enableADAT34 { return self.sampleRate <= 96000; }
- (BOOL)enableADAT5678 { return self.sampleRate <= 48000; }
- (NSArray *)popups { NSMutableArray *a = [NSMutableArray array]; for (NSString *k in MXOutlets(self)) if ([k hasSuffix:@"PopUpButton"]) [a addObject:MXOutlets(self)[k]]; return a; }
- (NSMenu *)routerSourcesMenu {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"Router Sources"]; m.autoenablesItems = NO; NSArray *a = self.device.constants[@"routerSourcePairs"]; __block int tag = 0;
    void (^add)(NSString *) = ^(NSString *t) { NSMenuItem *i = [m addItemWithTitle:t action:@selector(adjustMenuButtonValidity:) keyEquivalent:@""]; i.target = self; i.tag = tag; i.enabled = [self.device isValidMixPointPair:tag]; tag++; };
    add(@"Not Assigned"); [m addItem:NSMenuItem.separatorItem];
    for (NSDictionary *d in a) { NSString *p = d[@"port"]; int n = [d[@"count"] intValue];
        for (int i = 0; i < n; i++) add(n == 1 ? p : [p isEqualToString:@"Aux Send"] ? [NSString stringWithFormat:@"%@ %d", p, i + 1] : [NSString stringWithFormat:@"%@ %d/%d", p, 2 * i + 1, 2 * i + 2]);
        if ([d[@"separator"] boolValue] && d != a.lastObject) [m addItem:NSMenuItem.separatorItem]; }
    return m;
}
- (IBAction)adjustMenuButtonValidity:(id)x { for (MXMenuButton *b in [self popups]) b.selectionIsInvalid = ![self.device isValidMixPointPair:(int)b.selectedTag]; }
- (void)resetMenus { NSMenu *m = [self routerSourcesMenu]; for (MXMenuButton *b in [self popups]) { NSDictionary *i = [b infoForBinding:@"selectedTag"]; id v = [i[NSObservedObjectKey] valueForKeyPath:i[NSObservedKeyPathKey]]; b.menu = [m copy]; if ([v isKindOfClass:NSNumber.class]) [b selectItemWithTag:[v integerValue]]; } [self adjustMenuButtonValidity:nil]; }
- (void)refresh {
    BOOL spdif = self.isPortBSPDIF; NSDictionary *o = MXOutlets(self), *g = self.device.general;
    for (NSString *k in o) { if ([k hasPrefix:@"fSPDIFPortB"]) [o[k] setHidden:!spdif]; else if ([k hasPrefix:@"fADATOutB"]) [o[k] setHidden:spdif]; }
    [self resetMenus]; touch(self, @[@"subtextForADATPopUp34", @"subtextForADATPopUp5678", @"enableADAT34", @"enableADAT5678"]);
    // the last active input cannot be switched off
    NSDictionary *in = @{@"fActiveInputAnalog": @"activeInputsAnalog", @"fActiveInputOpticalA": @"activeInputsOpticalPortA", @"fActiveInputOpticalB": @"activeInputsOpticalPortB", @"fActiveInputSPDIF": @"activeInputsCoaxSPDIF"}; int n = 0; for (NSString *k in in) n += [g[in[k]] boolValue];
    for (NSString *k in in) [o[k] setEnabled:n > 1 || ![g[in[k]] boolValue]];
    int r = self.sampleRate, adat = r > 96000 ? 2 : r > 48000 ? 4 : 8; MXChannelReorderingView *v = o[@"fChannelReorderingView"];
    [v setChannelCount:[g[@"activeInputsAnalog"] boolValue] ? 8 : 0 forPortIndex:0]; [v setChannelCount:[g[@"activeInputsCoaxSPDIF"] boolValue] ? 2 : 0 forPortIndex:3];
    [v setChannelCount:[g[@"activeInputsOpticalPortA"] boolValue] ? adat : 0 forPortIndex:1]; [v setChannelCount:[g[@"activeInputsOpticalPortB"] boolValue] ? (spdif ? 2 : adat) : 0 forPortIndex:2];
}
- (void)loadDevice:(MXDevice *)d {
    [super loadDevice:d]; MXChannelReorderingView *v = MXOutlets(self)[@"fChannelReorderingView"]; [v setBlockDescriptions:d.constants[@"reorderableChannelBlocks"]]; [v bindOrder:d.general path:@"inputChannelOrdering"];
    for (NSString *k in MXSourceKeys()) [d.general addObserver:self forKeyPath:k options:0 context:kCtx]; [self refresh];
}
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)ch context:(void *)c { if (c == kCtx) [self refresh]; else [super observeValueForKeyPath:k ofObject:o change:ch context:c]; }
@end

#pragma mark settings
@interface MXHardwareSettingsController : MXTabItemController @end
@implementation MXHardwareSettingsController { BOOL busy; }
static NSString *const kVol[4] = {@"1_2", @"3_4", @"5_6", @"7_8"}, *const kVolOutlet[4] = {@"12", @"34", @"56", @"78"};
- (int)g:(NSString *)k { return [self.device.general[k] intValue]; }
- (BOOL)syncSourceIsADAT { int s = [self g:@"syncSource"]; return s == 5 || (s == 6 && [self g:@"opticalPortBMode"] == 0); }
- (BOOL)sampleRateMenuEnabled { return [self g:@"syncSource"] == 12; }
- (BOOL)standaloneSampleRatesVisible { return [self g:@"standaloneSyncSource"] == 12; }
- (BOOL)standaloneADATModesVisible { int s = [self g:@"standaloneSyncSource"]; return s == 5 || (s == 6 && [self g:@"standaloneOpticalPortBMode"] == 0); }
- (BOOL)autoStandaloneRate { int s = [self g:@"standaloneSyncSource"]; return s == 0 || s == 7; }
- (int)standaloneSampleRate { if ([self standaloneSampleRatesVisible]) return [self g:@"standaloneSampleRate"]; int m = [self g:@"standaloneSMUXMode"]; return m == 2 ? 176400 : m == 1 ? 88200 : m == 0 ? 44100 : 0; }
- (BOOL)standalonePortBEnablesSPDIF { int r = self.standaloneSampleRate; return (r >= 32000 && r <= 96000) || self.autoStandaloneRate; }
- (BOOL)standalonePortBEnablesADAT { return self.standaloneSampleRate >= 88200 || self.autoStandaloneRate; }
- (NSButton *)knob:(int)i { return MXOutlets(self)[[@"fMasterVolumeControl" stringByAppendingString:kVolOutlet[i]]]; }
- (NSString *)knobKey:(int)i { return [@"masterVolumeKnobAnalogOut" stringByAppendingString:kVol[i]]; }
- (void)refresh {
    if (busy) return; busy = YES; NSMutableDictionary *g = self.device.general; int b = [self g:@"standaloneOpticalPortBMode"];
    if (b == 1 && ![self standalonePortBEnablesSPDIF]) [g setValue:@0 forKey:@"standaloneOpticalPortBMode"];
    if (b == 0 && ![self standalonePortBEnablesADAT]) [g setValue:@1 forKey:@"standaloneOpticalPortBMode"];
    touch(self, @[@"syncSourceIsADAT", @"sampleRateMenuEnabled", @"standaloneSampleRatesVisible", @"standaloneADATModesVisible", @"standalonePortBEnablesSPDIF", @"standalonePortBEnablesADAT"]);
    for (int i = 0; i < 4; i++) [self knob:i].state = [self g:[self knobKey:i]] != 0; busy = NO;
}
- (void)loadDevice:(MXDevice *)d {
    [super loadDevice:d]; [self refresh]; NSMutableArray *k = [@[@"sampleRate", @"syncSource", @"opticalPortBMode", @"standaloneOpticalPortBMode", @"standaloneSampleRate", @"standaloneSyncSource", @"standaloneSMUXMode"] mutableCopy]; for (int i = 0; i < 4; i++) [k addObject:[self knobKey:i]];
    for (NSString *s in k) [d.general addObserver:self forKeyPath:s options:0 context:kCtx];
}
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)ch context:(void *)c { if (c == kCtx) [self refresh]; else [super observeValueForKeyPath:k ofObject:o change:ch context:c]; }
- (IBAction)masterVolumeCheckboxClicked:(NSButton *)b {
    for (int i = 0; i < 4; i++) if ([self knob:i] == b) { int now = [self.windowController volumeKnobActivePorts]; [self.windowController proposeVolumeKnobStates:b.state == NSControlStateValueOn ? now | 1 << i : now & ~(1 << i)]; }
    [self refresh];
}
@end

#pragma mark about
@interface MXKeyValueTextView : NSTextView - (void)setRows:(NSArray *)r; @end
@implementation MXKeyValueTextView
- (void)setRows:(NSArray *)rows {
    NSMutableAttributedString *s = [NSMutableAttributedString new]; CGFloat w = 0;
    NSDictionary *k = @{NSFontAttributeName: [NSFont fontWithName:@"Trebuchet MS Bold" size:11] ?: [NSFont boldSystemFontOfSize:11], NSForegroundColorAttributeName: NSColor.whiteColor}, *v = @{NSFontAttributeName: [NSFont fontWithName:@"Trebuchet MS" size:11] ?: [NSFont systemFontOfSize:11], NSForegroundColorAttributeName: NSColor.whiteColor};
    for (NSArray *r in rows) { w = MAX(w, [r[0] sizeWithAttributes:k].width); [s appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"\t%@\t", r[0]] attributes:k]]; [s appendAttributedString:[[NSAttributedString alloc] initWithString:[r[1] stringByAppendingString:r == rows.lastObject ? @"" : @"\n"] attributes:v]]; }
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.tabStops = @[[[NSTextTab alloc] initWithType:NSRightTabStopType location:w + 2], [[NSTextTab alloc] initWithType:NSLeftTabStopType location:w + 6]]; [s addAttribute:NSParagraphStyleAttributeName value:p range:NSMakeRange(0, s.length)];
    [self.textStorage setAttributedString:s];
}
@end
@interface MXAboutController : MXTabItemController @end
@implementation MXAboutController
- (void)loadDevice:(MXDevice *)d {
    [super loadDevice:d]; NSImageView *i = MXOutlets(self)[@"fAboutImageView"]; i.imageAlignment = NSImageAlignTop; i.imageScaling = NSImageScaleNone; i.image = [MXResourceBundle imageForResource:d.constants[@"aboutGraphicName"]];
    [MXOutlets(self)[@"fCopyRightTextView"] setString:d.constants[@"aboutCopyRightString"] ?: @""];
    NSDictionary *os = [NSDictionary dictionaryWithContentsOfFile:@"/System/Library/CoreServices/SystemVersion.plist"]; char cpu[256] = ""; size_t z = sizeof cpu; sysctlbyname("machdep.cpu.brand_string", cpu, &z, NULL, 0); uint64_t hz = 0; z = sizeof hz; sysctlbyname("hw.cpufrequency", &hz, &z, NULL, 0);
    NSString *name = [@(cpu) componentsSeparatedByString:@" @ "][0]; for (NSString *x in @[@"(R)", @"(TM)", @"CPU", @"Genuine"]) name = [name stringByReplacingOccurrencesOfString:x withString:@" "]; while ([name containsString:@"  "]) name = [name stringByReplacingOccurrencesOfString:@"  " withString:@" "]; name = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    [MXOutlets(self)[@"fSupportTextView"] setRows:@[@[loc(@"Hardware:"), d.constants[@"displayName"] ?: @""], @[loc(@"Firmware:"), loc(@"<unknown>")], @[loc(@"Software:"), [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: loc(@"<unknown>")],
        @[loc(@"OS:"), [NSString stringWithFormat:@"%@ %@ %@", os[@"ProductName"], os[@"ProductUserVisibleVersion"], os[@"ProductBuildVersion"]]], @[loc(@"Code:"), [NSString stringWithFormat:@"64-bit %@ %.3g GHz", name, hz / 1e9]]]];
}
- (IBAction)goToSenderTooltipURL:(id)b { NSURL *u = [NSURL URLWithString:[b toolTip] ?: @""]; if (u) [NSWorkspace.sharedWorkspace openURL:u]; }
@end

#pragma mark window
@interface MXWindowOwner : NSObject @end // stands in for the nib's app delegate
@implementation MXWindowOwner + (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; } - (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; } @end
static NSArray *loadNib(NSString *n, id owner) {
    NSData *d = [NSData dataWithContentsOfFile:[MXResourceBundle pathForResource:n ofType:@"nib"] ?: @""]; NSArray *t = nil; if (!d) { NSLog(@"missing nib %@", n); return nil; }
    return [[[NSNib alloc] initWithNibData:d bundle:MXResourceBundle] instantiateWithOwner:owner topLevelObjects:&t] ? t : nil;
}
@implementation MXPanelWindowController { NSMutableArray *nibObjects; }
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; }
- (NSArray *)loadNib:(NSString *)n owner:(id)o { if (!nibObjects) nibObjects = [NSMutableArray array]; NSArray *t = loadNib(n, o); if (t) [nibObjects addObject:t]; return t; }
- (NSTabView *)tabView { return MXOutlets(self)[@"fTabView"]; }
+ (instancetype)openWithDevice:(MXDevice *)d {
    MXWindowOwner *o = [MXWindowOwner new]; NSArray *t = loadNib(@"DeviceWindow", o); MXPanelWindowController *w = MXOutlets(o)[@"fDeviceWindowInstance"]; if (!w) return nil;
    w->nibObjects = [NSMutableArray arrayWithObject:t]; w.window = MXOutlets(w)[@"fPanelWindow"]; w.window.releasedWhenClosed = NO; w.device = d; [w loadPages]; w.window.delegate = (id)w; [w tabView:MXOutlets(w)[@"fTabView"] didSelectTabViewItem:[MXOutlets(w)[@"fTabView"] selectedTabViewItem]]; d.undoManager = [NSUndoManager new]; return w;
}
- (void)loadPages {
    NSTabView *tv = self.tabView; tv.delegate = nil; for (NSTabViewItem *i in tv.tabViewItems.copy) [tv removeTabViewItem:i];
    NSDictionary *names = @{@"MixerView": @"Mixer", @"RouterView": @"Router", @"HardwareSettingsView": @"Settings", @"AboutView": @"About"}; NSMutableArray *a = [NSMutableArray array];
    for (NSString *n in self.device.constants[@"controllerNibs"]) {
        [self loadNib:n owner:self]; MXTabItemController *c = MXOutlets(self)[@"fTabViewItemInstance"]; if (!c) continue; [a addObject:c]; c.windowController = self; [c loadDevice:self.device];
        NSTabViewItem *i = [[NSTabViewItem alloc] initWithIdentifier:c]; i.label = names[n] ?: n; NSView *box = [NSView new]; [box addSubview:c.rootView]; c.rootView.autoresizingMask = NSViewNotSizable; i.view = box; [tv addTabViewItem:i]; }
    self.pages = a; self.window.title = self.device.constants[@"displayName"]; tv.delegate = self; [tv selectTabViewItemAtIndex:0]; [self updateWindowFrameAnimated:NO];
}

#pragma mark settings files
static NSString *const kKnob[4] = {@"masterVolumeKnobAnalogOut1_2", @"masterVolumeKnobAnalogOut3_4", @"masterVolumeKnobAnalogOut5_6", @"masterVolumeKnobAnalogOut7_8"}, *const kKnobName[4] = {@"1/2", @"3/4", @"5/6", @"7/8"};
static int knobPorts(NSDictionary *g) { int m = 0; for (int i = 0; i < 4; i++) if ([g[kKnob[i]] respondsToSelector:@selector(intValue)] && [g[kKnob[i]] intValue]) m |= 1 << i; return m; }
- (NSDictionary *)meta { NSDictionary *c = self.device.constants; return @{@"deviceModelID": c[@"deviceModelID"], @"deviceDisplayName": c[@"displayName"], @"formatInfoVersion": @1}; }
- (NSDictionary *)deviceSettings { NSMutableDictionary *d = CFBridgingRelease(CFPropertyListCreateDeepCopy(NULL, (CFPropertyListRef)self.device.settings, kCFPropertyListMutableContainers)); d[@"meta"] = [self meta]; return d; }
- (int)volumeKnobActivePorts { return knobPorts(self.device.general); }
- (void)uploadVolumeKnobStates:(int)m { for (int i = 0; i < 4; i++) if ([self.device.general[kKnob[i]] intValue] != (m >> i & 1)) [self.device.general setValue:@(m >> i & 1) forKey:kKnob[i]]; }
// Taking a pair off the master knob sends full level to the speakers, so ask first; Cancel is the default.
- (void)proposeVolumeKnobStates:(int)to {
    int off = [self volumeKnobActivePorts] & ~to; if (!off || [NSUserDefaults.standardUserDefaults boolForKey:@"doNotShowMasterVolumeWarningAgain"]) { [self uploadVolumeKnobStates:to]; return; }
    NSMutableArray *n = [NSMutableArray array]; for (int i = 0; i < 4; i++) if (off >> i & 1) [n addObject:kKnobName[i]]; NSString *p = [n componentsJoinedByString:@", "];
    NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat:loc(@"MasterVolumeWarningTitle"), p]; a.informativeText = [NSString stringWithFormat:loc(@"MasterVolumeWarningText"), p, p, self.device.constants[@"displayName"]];
    [a addButtonWithTitle:loc(@"MasterVolumeWarningCancel")]; [a addButtonWithTitle:loc(@"MasterVolumeWarningDisable")]; a.showsSuppressionButton = YES;
    [a.suppressionButton bind:@"value" toObject:NSUserDefaultsController.sharedUserDefaultsController withKeyPath:@"values.doNotShowMasterVolumeWarningAgain" options:nil];
    [a beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r) { if (r == NSAlertSecondButtonReturn) [self uploadVolumeKnobStates:to]; }];
}
- (BOOL)setDeviceSettings:(NSDictionary *)d error:(NSString **)title info:(NSString **)info {
    NSDictionary *m = [d[@"meta"] isKindOfClass:NSDictionary.class] ? d[@"meta"] : nil, *me = [self meta], *g = d[@"generalSettings"]; NSString *mine = me[@"deviceDisplayName"];
    if (![g isKindOfClass:NSDictionary.class] || ![d[@"channelPairs"] isKindOfClass:NSArray.class] || (m && [m[@"formatInfoVersion"] intValue] > 1)) { if (title) *title = loc(@"BadFormatForSettingsDocumentMessage"); if (info) *info = loc(@"BadFormatForSettingsDocumentInfo"); return NO; }
    if (m && ![m[@"deviceModelID"] isEqual:me[@"deviceModelID"]]) { NSString *other = [NSString stringWithFormat:@"%@", m[@"deviceDisplayName"] ?: m[@"deviceModelID"] ?: loc(@"<unknown>")];
        if (title) *title = [NSString stringWithFormat:loc(@"WrongDeviceForSettingsDocumentMessage"), mine]; if (info) *info = [NSString stringWithFormat:loc(@"WrongDeviceForSettingsDocumentInfo"), other, mine, other]; return NO; }
    // The knob assignment is never changed by the load itself: it goes through the warning.
    int to = knobPorts(g); BOOL has = g[kKnob[0]] != nil; NSMutableDictionary *c = [d mutableCopy], *cg = [g mutableCopy]; for (int i = 0; i < 4; i++) [cg removeObjectForKey:kKnob[i]]; c[@"generalSettings"] = cg;
    [self.window makeFirstResponder:nil]; [self.device loadSettings:c]; if (has) [self proposeVolumeKnobStates:to]; return YES;
}
- (void)sheet:(NSString *)t info:(NSString *)i { NSAlert *a = [NSAlert new]; a.messageText = t ?: @""; a.informativeText = i ?: @""; [a beginSheetModalForWindow:self.window completionHandler:nil]; }
- (BOOL)loadSettingsFile:(NSURL *)u {
    NSData *f = [NSData dataWithContentsOfURL:u]; id d = f ? [NSPropertyListSerialization propertyListWithData:f options:0 format:NULL error:NULL] : nil; NSString *t = loc(@"BadFormatForSettingsDocumentMessage"), *i = loc(@"BadFormatForSettingsDocumentInfo");
    if ([d isKindOfClass:NSDictionary.class] && [self setDeviceSettings:d error:&t info:&i]) { [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL:u]; return YES; }
    [self sheet:t info:i]; return NO;
}
- (IBAction)saveDocumentAs:(id)x {
    NSSavePanel *p = [NSSavePanel savePanel]; p.allowedFileTypes = @[@"deviceSettings"]; p.nameFieldStringValue = self.device.constants[@"displayName"];
    [p beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r) { if (r != NSModalResponseOK) return; NSError *e = nil; NSData *d = [NSPropertyListSerialization dataWithPropertyList:self.deviceSettings format:NSPropertyListXMLFormat_v1_0 options:0 error:&e];
        if (d && [d writeToURL:p.URL options:NSDataWritingAtomic error:&e]) [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL:p.URL]; else [[NSAlert alertWithError:e] beginSheetModalForWindow:self.window completionHandler:nil]; }];
}
- (IBAction)revertToFactorySettings:(id)x {
    NSAlert *a = [NSAlert new]; a.messageText = loc(@"RevertSettingsMessage"); a.informativeText = loc(@"RevertSettingsInfo"); [a addButtonWithTitle:loc(@"Cancel")]; [a addButtonWithTitle:loc(@"Revert")];
    [a beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r) { if (r == NSAlertSecondButtonReturn) dispatch_async(dispatch_get_main_queue(), ^{ [self setDeviceSettings:self.device.factorySettings error:NULL info:NULL]; [self.device.undoManager removeAllActions]; }); }];
}
- (IBAction)goToAboutTab:(id)x { [self.tabView selectTabViewItemAtIndex:self.tabView.numberOfTabViewItems - 1]; }
- (IBAction)takePeakHoldDelayValueFromTag:(id)i { [self.device.general setValue:@([i tag]) forKey:@"peakHoldDelay"]; }
- (BOOL)validateMenuItem:(NSMenuItem *)i { if (i.action == @selector(takePeakHoldDelayValueFromTag:)) i.state = i.tag == [self.device.general[@"peakHoldDelay"] intValue]; return YES; }
- (NSUndoManager *)windowWillReturnUndoManager:(NSWindow *)w { return self.device.undoManager; }

- (void)tabView:(NSTabView *)t didSelectTabViewItem:(NSTabViewItem *)i { for (MXTabItemController *c in self.pages) [c tabWasSelected:c == i.identifier]; [self updateWindowFrameAnimated:self.window.isVisible]; }
// One size for every tab, as the user asked: the largest page. (The 1.1.4 code resizes the window per tab.)
// Only adding Aux rows can make it grow. Content = page + (20, 53); the top edge stays put.
- (void)updateWindowFrameAnimated:(BOOL)a {
    if (!self.pages.count) return; NSWindow *w = self.window; NSSize z = NSZeroSize; for (MXTabItemController *c in self.pages) { z.width = MAX(z.width, c.idealSize.width); z.height = MAX(z.height, c.idealSize.height); }
    NSRect f = [w frameRectForContentRect:NSMakeRect(0, 0, z.width + 20, z.height + 53)]; f.origin = NSMakePoint(w.frame.origin.x, NSMaxY(w.frame) - f.size.height);
    if (!NSEqualRects(f, w.frame)) [w setFrame:f display:YES animate:a]; [self layoutPages]; self.tabView.needsDisplay = YES;
}
// Smaller pages sit at the top left, as the user remembers them. The original tab view trims (10, 6) off each page.
- (void)layoutPages {
    NSSize b = self.tabView.contentRect.size;
    for (NSTabViewItem *i in self.tabView.tabViewItems) { MXTabItemController *c = i.identifier; [i.view setFrameSize:b]; NSSize z = NSMakeSize(c.idealSize.width - 10, c.idealSize.height - 6); c.rootView.frame = NSMakeRect(0, b.height - z.height, z.width, z.height); [c layoutPage]; }
}
@end
