// The 64-bit control panel. Like the original it controls a connected ProFire 2626 from the start; its state before that is saved first.
//   --offline          do not touch the card
//   --restore FILE     put a saved state back and quit
#import "MXConnect.h"
static MXPanelWindowController *panel; static BOOL useCard;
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
    useCard = !(c > 1 && !strcmp(v[1], "--offline"));
    [NSApp run]; } return 0; }
