// The 64-bit control panel. Offline: it shows and edits settings in memory, it never opens the card.
#import "../src/MXPanel.h"
@interface AppDelegate : NSObject <NSApplicationDelegate> { MXPanelWindowController *panel; } @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    MXDevice *d = [[MXDevice alloc] initWithModel:@"ProFire 2626"]; panel = d ? [MXPanelWindowController openWithDevice:d] : nil;
    if (!panel) { NSAlert *a = [NSAlert new]; a.messageText = @"Risorse del pannello originale non trovate."; [a runModal]; [NSApp terminate:nil]; return; }
    panel.window.title = [panel.window.title stringByAppendingString:@" (prova, non collegata alla scheda)"]; [panel.window center]; [panel showWindow:nil]; [NSApp activateIgnoringOtherApps:YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
@end
int main(int c, const char **v) { @autoreleasepool {
    [NSApplication sharedApplication]; MXResourceBundle = NSBundle.mainBundle; static AppDelegate *d; d = [AppDelegate new]; NSApp.delegate = d; [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSValueTransformer setValueTransformer:[NSClassFromString(@"MXDisplayNameForSampleRateTransformer") new] forName:@"DisplayNameForSampleRate"];
    NSMenu *bar = [NSMenu new], *m = [NSMenu new]; [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu = m; [m addItemWithTitle:@"Hide" action:@selector(hide:) keyEquivalent:@"h"]; [m addItem:NSMenuItem.separatorItem]; [m addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"]; NSApp.mainMenu = bar;
    [NSApp run]; } return 0; }
