// Strip controllers. The nibs already bind every control to selection.<key> of these object controllers.
#import "MXPanel.h"
#import <objc/runtime.h>
// Modern NSNib only connects outlets that have a setter or ivar, so setF<Name>: is created on demand
// and the value kept in a per-object dictionary, readable by KVC as f<Name>.
static char kOutlets;
NSMutableDictionary *MXOutlets(id o) { NSMutableDictionary *d = objc_getAssociatedObject(o, &kOutlets); if (!d) { d = [NSMutableDictionary new]; objc_setAssociatedObject(o, &kOutlets, d, OBJC_ASSOCIATION_RETAIN); } return d; }
static void setOutlet(id self, SEL c, id v) { NSString *k = NSStringFromSelector(c); k = [@"f" stringByAppendingString:[k substringWithRange:NSMakeRange(4, k.length - 5)]]; if (v) MXOutlets(self)[k] = v; else [MXOutlets(self) removeObjectForKey:k]; }
BOOL MXResolveOutlet(Class cls, SEL c) { const char *n = sel_getName(c); size_t l = strlen(n); if (l < 7 || strncmp(n, "setF", 4) || !isupper(n[4]) || strchr(n, ':') != n + l - 1) return NO; return class_addMethod(cls, c, (IMP)setOutlet, "v@:@"); }
@implementation MXTabItemController
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; }
- (NSView *)rootView { return MXOutlets(self)[@"fRootView"]; }
- (void)loadDevice:(MXDevice *)d { self.device = d; self.idealSize = self.rootView.frame.size; [MXOutlets(self)[@"fDeviceSettings"] setContent:d.general]; }
- (void)tabWasSelected:(BOOL)b {}
- (void)layoutPage {}
@end
static BOOL optionKey(void) { return (NSApp.currentEvent.modifierFlags & NSEventModifierFlagOption) != 0; }
@implementation MXMixerController
- (void)setAllChannelsBoolValue:(BOOL)v forKeyPrefix:(NSString *)p hasLeftRight:(BOOL)lr {
    for (id d in self.device.settings[@"channelPairs"]) { if (!lr) [d setValue:@(v) forKey:p]; else { [d setValue:@(v) forKey:[p stringByAppendingString:@"L"]]; [d setValue:@(v) forKey:[p stringByAppendingString:@"R"]]; } }
}
- (IBAction)linkButtonClick:(id)b { if (optionKey()) [self setAllChannelsBoolValue:[b intValue] forKeyPrefix:@"link" hasLeftRight:NO]; }
- (IBAction)muteButtonClick:(id)b { if (optionKey()) [self setAllChannelsBoolValue:[b intValue] forKeyPrefix:@"mute" hasLeftRight:YES]; }
- (IBAction)soloButtonClick:(id)b { if (optionKey()) [self setAllChannelsBoolValue:[b intValue] forKeyPrefix:@"solo" hasLeftRight:YES]; [self updateSolo]; }
- (void)updateSolo {
    BOOL any = NO; for (id d in self.device.settings[@"channelPairs"]) any |= [d[@"soloL"] boolValue] || [d[@"soloR"] boolValue];
    for (MXCartridgeController *c in self.cartridges) [c setMonitorIsQuiet:@(any)];
}
@end
static void *kSourceChoice = &kSourceChoice, *kSource = &kSource, *kSolo = &kSolo, *kRows = &kRows;
@implementation MXMixerControllerProFire2626 { int wanted; NSTimer *meters; }
- (void)tabWasSelected:(BOOL)on { // meters run only while the mixer is shown, 15 times a second like the original
    [meters invalidate]; meters = nil; if (!on) return; __weak typeof(self) me = self;
    meters = [NSTimer timerWithTimeInterval:1 / 15.0 repeats:YES block:^(NSTimer *t) { [me updatePeakMeters]; }]; [NSRunLoop.currentRunLoop addTimer:meters forMode:NSRunLoopCommonModes];
}
- (void)updatePeakMeters { NSData *w = self.device.rawPeaks ? self.device.rawPeaks() : nil; if (!w) return; int i = 0;
    for (id c in self.cartridges) if ([c respondsToSelector:@selector(updateLeftPeak:rightPeak:)]) { [c updateLeftPeak:[self.device peakInWords:w atIndex:i] rightPeak:[self.device peakInWords:w atIndex:i + 1]]; i += 2; } }
- (IBAction)clearMeters:(id)x { for (id c in self.cartridges) if ([c respondsToSelector:@selector(clearMeters:)]) [(MXChannelStripController *)c clearMeters:x != nil]; }
- (id)loadCartridge:(NSString *)n { if (![self.windowController loadNib:n owner:self]) return nil; return MXOutlets(self)[@"fCartridgeInstance"]; }
- (NSMenu *)inputSourcesMenu {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"Mixer Input Sources"]; m.autoenablesItems = NO; NSArray *a = self.device.constants[@"inputChannelSources"]; int tag = 0;
    for (NSDictionary *d in a) { NSString *port = d[@"port"];
        for (int i = 0; i < [d[@"count"] intValue]; i++, tag++) { NSString *t = [port hasPrefix:@"S/PDIF"] ? [NSString stringWithFormat:@"%@ %s", port, i ? "R" : "L"] : [NSString stringWithFormat:@"%@ %d", port, i + 1];
            NSMenuItem *it = [m addItemWithTitle:t action:@selector(validateMenuButton:) keyEquivalent:@""]; it.tag = tag + 1; it.target = self; it.enabled = [self.device isValidMixPointPair:tag / 2 + 1]; }
        if ([d[@"separator"] boolValue] && d != a.lastObject) [m addItem:NSMenuItem.separatorItem]; }
    return m;
}
- (IBAction)validateMenuButton:(id)x { for (id c in self.cartridges) if ([c respondsToSelector:@selector(validateSources:)]) [c validateSources:self.device]; }
- (void)rebuildMenus { NSMenu *m = [self inputSourcesMenu]; for (id c in self.cartridges) if ([c respondsToSelector:@selector(setInputSourcesMenu:)]) [c setInputSourcesMenu:m]; [self validateMenuButton:nil]; }
- (void)loadDevice:(MXDevice *)d {
    [super loadDevice:d]; NSView *cv = MXOutlets(self)[@"fCartridgesView"], *bg = MXOutlets(self)[@"fMixerBackgroundView"]; [self.rootView addSubview:bg positioned:NSWindowBelow relativeTo:cv];
    NSMutableArray *list = [NSMutableArray array]; CGFloat x = 0; int n = (int)[d.settings[@"channelPairs"] count];
    for (int i = 0; i < n + 2; i++) {
        MXCartridgeController *c = [self loadCartridge:d.constants[i < n ? @"nibNameForStereoChannelPair" : i == n ? @"nibNameForLabelCartridge" : @"nibNameForMasterMixCartridge"]]; if (!c) continue; [list addObject:c];
        if (i < n) { [(id)c setInputSourcesMenu:[self inputSourcesMenu]]; [(id)c setChannelConstants:d.constants[@"channels"][i]]; [(id)c setChannelSettings:d.settings[@"channelPairs"][i]]; }
        if (i > n) [(id)c setChannelSettings:d.settings[@"masterMixPair"]];
        if (i != n) [(id)c setDeviceSettings:d.general];
        NSRect f = c.view.frame; f.origin = NSMakePoint(x, 0); c.view.frame = f; [cv addSubview:c.view]; x += f.size.width;
    }
    self.cartridges = list; [self rebuildMenus]; wanted = [d.general[@"auxRowCount"] intValue]; [self applyAuxRows];
    for (NSString *k in MXSourceKeys()) [d.general addObserver:self forKeyPath:k options:0 context:kSource];
    [d.general addObserver:self forKeyPath:@"auxRowCount" options:0 context:kRows];
    for (id p in d.settings[@"channelPairs"]) { for (NSString *k in @[@"soloL", @"soloR"]) [p addObserver:self forKeyPath:k options:0 context:kSolo]; for (NSString *k in @[@"mixerSourceL", @"mixerSourceR"]) [p addObserver:self forKeyPath:k options:0 context:kSourceChoice]; }
    [self updateSolo];
}
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)ch context:(void *)c {
    if (c == kSourceChoice) { dispatch_async(dispatch_get_main_queue(), ^{ [self validateMenuButton:nil]; }); return; } // after the menus have followed
    if (c == kSource) { [self rebuildMenus]; if ([k isEqualToString:@"sampleRate"]) [self applyAuxRows]; }
    else if (c == kSolo) [self updateSolo];
    else if (c == kRows) { int n = MAX(1, MIN(7, [self.device.general[@"auxRowCount"] intValue])); if (n != wanted) { wanted = n; [self applyAuxRows]; } } // undo or a loaded file
    else [super observeValueForKeyPath:k ofObject:o change:ch context:c];
}
- (int)visibleAuxRowCount { return wanted > 1 && [self.device.general[@"sampleRate"] intValue] > 96000 ? 1 : wanted; }
- (NSSize)idealSize { NSSize z = [super idealSize]; z.height -= 43 * (7 - [self visibleAuxRowCount]); return z; }
- (void)layoutPage {
    NSView *cv = MXOutlets(self)[@"fCartridgesView"], *bg = MXOutlets(self)[@"fMixerBackgroundView"];
    cv.autoresizingMask = bg.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin; CGFloat dy = self.rootView.frame.size.height - self.idealSize.height; // the tab view trims 6 px; the nib anchors the strips at the bottom, the background at the top
    NSRect f = cv.frame; f.origin.y = 0; cv.frame = f; f = bg.frame; f.origin.y = 4 + dy; bg.frame = f;
}
- (void)applyAuxRows {
    int n = [self visibleAuxRowCount]; [(id)MXOutlets(self)[@"fMixerBackgroundView"] setAuxRowCount:n]; for (MXCartridgeController *c in self.cartridges) [c setAuxRowCount:n];
    [self layoutPage]; [self.windowController updateWindowFrameAnimated:NO];
}
- (void)adjustAuxRowCount:(int)n { wanted = n; [self applyAuxRows]; [self.device.general setValue:@(n) forKey:@"auxRowCount"]; }
- (IBAction)collapseAuxRow:(id)b { if (optionKey()) [self adjustAuxRowCount:1]; else if (wanted >= 2) [self adjustAuxRowCount:wanted - 1]; }
- (IBAction)expandAuxRow:(id)b { if (optionKey()) [self adjustAuxRowCount:7]; else if (wanted <= 6) [self adjustAuxRowCount:wanted + 1]; }
- (IBAction)muteAuxRow:(id)b { if (optionKey()) for (int i = 1; i <= 7; i++) [self.device.general setValue:@([b intValue] != 0) forKey:[NSString stringWithFormat:@"auxMute%d", i]]; }
@end
@implementation MXCartridgeController { NSMapTable *home; }
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; }
- (NSView *)view { return MXOutlets(self)[@"fCartridgeView"]; }
- (NSArray *)auxRowPrefixes { return @[]; }
- (void)setMonitorIsQuiet:(NSNumber *)q {}
// Shows rows 1...n; everything above the hidden ones slides down, 43 px per row. Always starts from the nib's frames.
- (void)setAuxRowCount:(int)n {
    if (!home) { home = [NSMapTable strongToStrongObjectsMapTable]; for (NSView *v in self.view.subviews) [home setObject:[NSValue valueWithRect:v.frame] forKey:v]; }
    CGFloat top = -1; NSMutableSet *gone = [NSMutableSet set];
    for (NSString *k in MXOutlets(self)) for (NSString *p in self.auxRowPrefixes) if ([k hasPrefix:p]) {
        int row = [k substringFromIndex:p.length].intValue; NSView *v = MXOutlets(self)[k]; if (row < 1 || row > 7 || ![v isKindOfClass:NSView.class]) continue;
        v.hidden = row > n; if (row > n) { [gone addObject:v]; top = MAX(top, NSMaxY([[home objectForKey:v] rectValue])); } }
    for (NSView *v in home) { NSRect f = [[home objectForKey:v] rectValue]; if (top > 0 && f.origin.y > top - 4 && ![gone containsObject:v]) f.origin.y -= 43 * (7 - n); [v setFrameOrigin:f.origin]; }
    self.view.needsDisplay = YES;
}
@end
@implementation MXCartridgeControllerProFire2626 @end
static void *kPair = &kPair;
@protocol MXMeter - (void)clear; - (void)clearPeakHold; - (void)setFloatValue:(float)v; @end
@interface MXMenuButton : NSPopUpButton @property (nonatomic) BOOL selectionIsInvalid; @end
@implementation MXChannelStripController
- (NSArray *)auxRowPrefixes { return @[@"fAux"]; }
- (NSString *)type { return [self valueForKeyPath:@"fChannelConstants.content.left.type"]; }
- (BOOL)shouldHideDivider { return [[[self channelDictionary] valueForKeyPath:@"left.number"] isEqualToString:@"1"]; }
+ (NSSet *)keyPathsForValuesAffectingShouldHideDivider { return [NSSet setWithObject:@"channelDictionary"]; }
- (NSDictionary *)channelDictionary { return [MXOutlets(self)[@"fChannelConstants"] content]; }
- (void)setChannelConstants:(NSDictionary *)d { [self willChangeValueForKey:@"channelDictionary"]; [MXOutlets(self)[@"fChannelConstants"] setContent:d]; [self didChangeValueForKey:@"channelDictionary"]; }
- (id)settings { return [MXOutlets(self)[@"fChannelSettings"] content]; }
- (void)setChannelSettings:(id)d {
    [MXOutlets(self)[@"fChannelSettings"] setContent:d]; NSArray *aux = @[@"fFader", @"fAux1", @"fAux2", @"fAux3", @"fAux4", @"fAux5", @"fAux6", @"fAux7"]; // not the pan knobs
    for (NSString *k in aux) for (NSString *side in @[@"L", @"R"]) [MXOutlets(self)[[k stringByAppendingString:side]] bind:@"linkActive" toObject:MXOutlets(self)[@"fChannelSettings"] withKeyPath:@"selection.link" options:nil];
    for (NSString *k in @[@"muteL", @"muteR", @"soloL", @"soloR"]) if (d[k]) [d addObserver:self forKeyPath:k options:NSKeyValueObservingOptionNew context:kPair];
}
// While linked, mute and solo of one side follow the other.
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)ch context:(void *)c {
    if (c != kPair) { [super observeValueForKeyPath:k ofObject:o change:ch context:c]; return; }
    static BOOL busy; if (busy || ![[o valueForKey:@"link"] boolValue]) return; busy = YES;
    [o setValue:ch[NSKeyValueChangeNewKey] forKey:[[k substringToIndex:4] stringByAppendingString:[k hasSuffix:@"L"] ? @"R" : @"L"]]; busy = NO;
}
- (void)setMonitorIsQuiet:(NSNumber *)q { if (![self isMemberOfClass:MXChannelStripController.class]) return;
    for (NSString *s in @[@"L", @"R"]) [MXOutlets(self)[[@"fMuteButton" stringByAppendingString:s]] setImage:[NSImage themeImageNamed:q.boolValue && ![[self settings][[@"solo" stringByAppendingString:s]] boolValue] ? @"mute-half-lit.png" : @"mute-dim.png"]]; }
- (void)setInputSourcesMenu:(NSMenu *)m { for (NSString *k in @[@"fInputSelectorL", @"fInputSelectorR"]) { NSPopUpButton *b = MXOutlets(self)[k]; NSInteger t = b.selectedTag; b.menu = [m copy]; id v = [self settings][[@"mixerSource" stringByAppendingString:[k substringFromIndex:14]]]; [b selectItemWithTag:v ? [v integerValue] : t]; } }
- (void)validateSources:(MXDevice *)d { for (NSString *k in @[@"fInputSelectorL", @"fInputSelectorR"]) { NSPopUpButton *b = MXOutlets(self)[k]; [(id)b setSelectionIsInvalid:![d isValidMixPointPair:((int)b.selectedTag - 1) / 2 + 1]]; } }
- (NSArray *)meters { NSMutableArray *a = [NSMutableArray array]; for (NSString *k in @[@"fPeakMeterView1", @"fPeakMeterView2"]) if (MXOutlets(self)[k]) [a addObject:MXOutlets(self)[k]]; return a; }
- (void)setDeviceSettings:(id)d { NSObjectController *o = MXOutlets(self)[@"fDeviceSettings"]; [o setContent:d]; if (o) for (id m in [self meters]) for (NSString *k in @[@"peakHoldDelay", @"peakHoldClipsOnly"]) [m bind:k toObject:o withKeyPath:[@"selection." stringByAppendingString:k] options:nil]; }
- (void)updateLeftPeak:(int)l rightPeak:(int)r { int v[2] = {l, r}, i = 0; for (id<MXMeter> m in [self meters]) [m setFloatValue:v[i++ & 1]]; }
- (void)clearMeters:(BOOL)all { for (id<MXMeter> m in [self meters]) { [m clearPeakHold]; if (all) [m clear]; } }
- (void)awakeFromNib { NSImage *i = [NSImage themeImageNamed:@"input-popup"]; for (NSString *k in @[@"fInputSelectorL", @"fInputSelectorR"]) if (MXOutlets(self)[k]) [MXOutlets(self)[k] performSelector:@selector(setMxImage:) withObject:i]; }
@end
@implementation MXMasterCartridgeController
- (NSArray *)auxRowPrefixes { return @[@"fAuxRowMuteButton"]; }
- (void)setAuxRowCount:(int)n {
    [super setAuxRowCount:n]; int rate = [[MXOutlets(self)[@"fDeviceSettings"] valueForKeyPath:@"selection.sampleRate"] intValue];
    [MXOutlets(self)[@"fCollapseButton1"] setEnabled:n > 1]; [MXOutlets(self)[@"fExpandButton1"] setEnabled:rate > 96000 ? n <= 0 : n < 7];
}
- (NSDictionary *)channelDictionary { static NSDictionary *d; if (!d) d = @{@"left": @{@"number": @"MIXER OUT"}}; return d; }
@end
@interface MXLabelCartridgeController : MXCartridgeControllerProFire2626 @end
@implementation MXLabelCartridgeController
- (NSArray *)auxRowPrefixes { return @[@"fAuxLabel"]; }
@end
