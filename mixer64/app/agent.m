// ProFire Agent, 64-bit. As the original: invisible, sets the card up when it appears, stands aside while the control panel is open.
//   --status   say what it sees and quit; touches nothing
#import "MXConnect.h"
#import <IOKit/IOKitLib.h>
static NSString *const kPanel = @"local.profire2626.mixer64";
static MXDevice *device; static BOOL paused; static int attempt;
static void detach(void) { attempt++; [clockTimer invalidate]; clockTimer = nil; device.settingChanged = nil; device.rawPeaks = nil; card = nil; port = nil; device = nil; }
static void attach(int mine, int tries) {
    if (mine != attempt || paused || card) return;
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES)[0] stringByAppendingPathComponent:@"ProFireMixer"];
    MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; d.preferencePath = [dir stringByAppendingPathComponent:@"ProFire 2626 settings.plist"]; [d loadPersistentSettings]; d.preferencePath = nil; // the panel owns the file
    if (connectCard(d, dir)) { device = d; NSLog(@"ProFire 2626 ready"); return; }
    card = nil; port = nil; // the driver and CoreAudio need a moment after the card appears
    if (tries > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ attach(mine, tries - 1); });
}
static void arrived(void *ctx, io_iterator_t it) { io_object_t o; BOOL any = NO; while ((o = IOIteratorNext(it))) { any = YES; IOObjectRelease(o); } if (any && !paused) { detach(); attach(attempt, 15); } }
static void gone(void *ctx, io_iterator_t it) { io_object_t o; BOOL any = NO; while ((o = IOIteratorNext(it))) { any = YES; IOObjectRelease(o); } if (any) detach(); }
int main(int c, const char **v) { @autoreleasepool {
    [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited]; MXResourceBundle = NSBundle.mainBundle; agentMode = YES;
    paused = [NSRunningApplication runningApplicationsWithBundleIdentifier:kPanel].count > 0;
    if (c > 1 && !strcmp(v[1], "--status")) {
        io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("com_m_audio_FW2626AudioDevice")); id f = s ? CFBridgingRelease(IORegistryEntryCreateCFProperty(s, CFSTR("MADeviceInitialized"), 0, 0)) : nil;
        printf("card: %s\nset up already: %s\ncontrol panel open: %s\nsettings readable: %s\n", s ? "present" : "absent", f ? "yes" : "no", paused ? "yes (I would wait)" : "no", [[MXDevice alloc] initWithModel:@"ProFire 2626"] ? "yes" : "NO"); return 0; }
    NSNotificationCenter *w = NSWorkspace.sharedWorkspace.notificationCenter;
    BOOL (^isPanel)(NSNotification *) = ^BOOL(NSNotification *n) { return [[n.userInfo[NSWorkspaceApplicationKey] bundleIdentifier] isEqualToString:kPanel]; };
    [w addObserverForName:NSWorkspaceDidLaunchApplicationNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { if (isPanel(n)) { paused = YES; detach(); } }];
    [w addObserverForName:NSWorkspaceDidTerminateApplicationNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { if (isPanel(n)) { paused = NO; detach(); attach(attempt, 15); } }];
    IONotificationPortRef p = IONotificationPortCreate(kIOMasterPortDefault); CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(p), kCFRunLoopCommonModes);
    io_iterator_t in, out;
    IOServiceAddMatchingNotification(p, kIOFirstMatchNotification, IOServiceMatching("com_m_audio_FW2626AudioDevice"), arrived, NULL, &in); arrived(NULL, in);
    IOServiceAddMatchingNotification(p, kIOTerminatedNotification, IOServiceMatching("com_m_audio_FW2626AudioDevice"), gone, NULL, &out); gone(NULL, out);
    [NSApp run]; } return 0; }
