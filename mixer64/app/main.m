// The 64-bit control panel. Offline unless started with --card: then it sends the settings to the ProFire 2626 as the original does.
//   --card             save the card's present state, then control it
//   --restore FILE     put a saved state back and quit
#import "MXFireWirePort.h"
static MXPanelWindowController *panel; static MXFireWirePort *port; static MXCardLink *card; static NSTimer *mixerTimer; static BOOL useCard;
static void alert(NSString *t, NSString *i) { NSAlert *a = [NSAlert new]; a.messageText = t; a.informativeText = i; [a runModal]; }
static void moveLevels(void) { if (!mixerTimer) mixerTimer = [NSTimer scheduledTimerWithTimeInterval:.01 repeats:YES block:^(NSTimer *t) { if (![card mixerStep]) { [t invalidate]; mixerTimer = nil; } }]; }
static BOOL connectCard(MXDevice *d, NSString *dir) {
    port = [MXFireWirePort port]; card = port ? [[MXCardLink alloc] initWithDevice:d port:port] : nil; NSDictionary *was = [card snapshot]; if (!was) { alert(@"ProFire 2626 not available.", @"The panel works offline."); return NO; }
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyyMMdd-HHmmss"; [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil]; NSString *file = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"card-before-%@.plist", [f stringFromDate:NSDate.date]]];
    if (![was writeToFile:file atomically:YES]) { alert(@"Cannot save the card's present state.", @"Nothing was sent to it."); return NO; } NSLog(@"card state saved in %@", file);
    [d.general setValue:@(port.sampleRate) forKey:@"sampleRate"]; if (![card sendEverything]) { alert(@"The ProFire 2626 did not accept the settings.", card.failure); return NO; } moveLevels();
    static NSMutableSet *keys; keys = [NSMutableSet set]; __weak MXDevice *w = d;
    d.settingChanged = ^(NSString *k) { if (!keys.count) dispatch_async(dispatch_get_main_queue(), ^{ NSSet *all = keys.copy; [keys removeAllObjects]; BOOL routed = NO, aimed = NO; // one transfer for changes made together
            for (NSString *x in all) { if ([x isEqualToString:@"sampleRate"]) { port.sampleRate = [w.general[x] intValue]; continue; } BOOL r = [x hasPrefix:@"mixerSource"] || [x hasPrefix:@"outputRoutingPair"] || [x hasPrefix:@"active"] || [x isEqualToString:@"inputChannelOrdering"], l = [x hasPrefix:@"level"] || [x hasPrefix:@"pan"] || [x hasPrefix:@"aux"] || [x hasPrefix:@"mute"] || [x hasPrefix:@"solo"]; if ((r && routed) || (l && aimed)) continue; routed |= r; aimed |= l; [card settingChanged:x]; }
            if (aimed) moveLevels(); if (card.failure) { w.settingChanged = nil; alert(@"The ProFire 2626 stopped accepting settings.", card.failure); } }); [keys addObject:k]; };
    port.rateChanged = ^(int r) { if (r && r != [w.general[@"sampleRate"] intValue]) [w.general setValue:@(r) forKey:@"sampleRate"]; }; d.rawPeaks = ^NSData *{ return [card peaks]; }; return YES;
}
BOOL MXResolveOutlet(Class cls, SEL c);
@interface MXDeviceListController : NSObject @end // in the original it watches the FireWire bus
@implementation MXDeviceListController + (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; } @end
// Open, Load Recent and double-clicked files all end up here; a settings file goes into the panel, it is not a document window.
@interface MXDeviceSettingsDocument : NSDocument @end
@implementation MXDeviceSettingsDocument @end
@interface MXSettingsFiles : NSDocumentController @end
@implementation MXSettingsFiles
- (void)openDocumentWithContentsOfURL:(NSURL *)u display:(BOOL)b completionHandler:(void (^)(NSDocument *, BOOL, NSError *))h { [panel loadSettingsFile:u]; h(nil, NO, [NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]); }
@end
@interface MXPanelAppDelegate : NSObject <NSApplicationDelegate> @property (nonatomic, strong) id deviceOfFrontmostWindow; @end
@implementation MXPanelAppDelegate
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; NSString *dir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0] stringByAppendingPathComponent:@"ProFireMixer"];
    d.preferencePath = [dir stringByAppendingPathComponent:@"ProFire 2626 settings.plist"]; [d loadPersistentSettings]; panel = d ? [MXPanelWindowController openWithDevice:d] : nil;
    if (!panel) { NSAlert *a = [NSAlert new]; a.messageText = @"Original panel resources not found."; [a runModal]; [NSApp terminate:nil]; return; }
    [MXOutlets(self)[@"fDeviceSettings"] setContent:d.general]; self.deviceOfFrontmostWindow = d;
    BOOL live = useCard && connectCard(d, dir); if (!live) panel.window.title = [panel.window.title stringByAppendingString:@" (offline)"]; [panel.window center]; [panel showWindow:nil]; [NSApp activateIgnoringOtherApps:YES];
}
- (void)applicationWillTerminate:(NSNotification *)n { [panel.window makeFirstResponder:nil]; [panel.device savePersistentSettings]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)applicationShouldOpenUntitledFile:(NSApplication *)a { return NO; }
- (IBAction)goToSenderTooltipURL:(id)i { NSURL *u = [NSURL URLWithString:[i toolTip] ?: @""]; if (u) [NSWorkspace.sharedWorkspace openURL:u]; }
- (IBAction)doNothing:(id)x {}
- (IBAction)toggleMouseTrackingAxis:(id)i { [NSUserDefaults.standardUserDefaults setInteger:[i tag] forKey:@"MXKnobViewTrackAxis"]; }
- (BOOL)validateMenuItem:(NSMenuItem *)i { if (i.action == @selector(toggleMouseTrackingAxis:)) i.state = i.tag == [NSUserDefaults.standardUserDefaults integerForKey:@"MXKnobViewTrackAxis"]; return YES; }
@end
// Nothing here may ever touch the firmware, and the original Debug menu was hidden too.
static void prune(NSMenu *m) { for (NSMenuItem *i in m.itemArray.copy) { if (i.action == NSSelectorFromString(@"upgradeFirmware:") || i.action == NSSelectorFromString(@"removeTestDevice:") || [i.title isEqualToString:@"Debug"]) [m removeItem:i]; else if (i.submenu) prune(i.submenu); } }
static void dump(NSMenu *m, int d) { for (NSMenuItem *i in m.itemArray) { printf("%*s%s%s%s\n", d * 4, "", i.separatorItem ? "---" : i.title.UTF8String, i.keyEquivalent.length ? "  key " : "", i.keyEquivalent.UTF8String); if (i.submenu) dump(i.submenu, d + 1); } }
int main(int c, const char **v) { @autoreleasepool {
    [NSApplication sharedApplication]; MXResourceBundle = NSBundle.mainBundle; static NSArray *keep; (void)[MXSettingsFiles new]; // the first one made becomes the shared controller
    [NSValueTransformer setValueTransformer:[NSClassFromString(@"MXDisplayNameForSampleRateTransformer") new] forName:@"DisplayNameForSampleRate"];
    NSNib *n = [[NSNib alloc] initWithNibNamed:@"MainMenu" bundle:nil]; NSArray *t = nil; [n instantiateWithOwner:NSApp topLevelObjects:&t]; keep = t; (void)keep;
    if (!NSApp.mainMenu) for (id o in t) if ([o isKindOfClass:NSMenu.class]) NSApp.mainMenu = o; prune(NSApp.mainMenu);
    if (c > 1 && !strcmp(v[1], "--menu")) { printf("delegate %s\n", object_getClassName(NSApp.delegate)); dump(NSApp.mainMenu, 0); return 0; }
    if (c > 2 && !strcmp(v[1], "--restore")) { MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; NSDictionary *was = [NSDictionary dictionaryWithContentsOfFile:@(v[2])]; port = was ? [MXFireWirePort port] : nil; BOOL ok = port && [[[MXCardLink alloc] initWithDevice:d port:port] restore:was]; puts(ok ? "card state restored" : "NOT restored"); return !ok; }
    useCard = c > 1 && !strcmp(v[1], "--card");
    [NSApp run]; } return 0; }
