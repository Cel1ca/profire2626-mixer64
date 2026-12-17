// Offline renderer: loads the original nibs in 64-bit, draws them to PNG. Never opens the card.
#import "../src/MXTheme.h"
#import <objc/runtime.h>
#include "classes.h"
static char kOut; static NSMutableDictionary *outs(id s) { NSMutableDictionary *d = objc_getAssociatedObject(s, &kOut); if (!d) { d = NSMutableDictionary.new; objc_setAssociatedObject(s, &kOut, d, OBJC_ASSOCIATION_RETAIN); } return d; }
static id undef(id s, SEL c, id k) { return outs(s)[k]; }
static void setundef(id s, SEL c, id v, id k) { if (v) outs(s)[k] = v; }
static Class make(const char *n, int depth) { Class c = objc_getClass(n); if (c || depth > 9) return c; const char *s = 0;
    for (size_t i = 0; i < sizeof CL / sizeof *CL; i++) if (!strcmp(CL[i][0], n)) s = CL[i][1]; if (!s) return nil;
    Class p = objc_getClass(s) ?: make(s, depth + 1) ?: NSObject.class; c = objc_allocateClassPair(p, n, 0);
    class_addMethod(c, @selector(valueForUndefinedKey:), (IMP)undef, "@@:@"); class_addMethod(c, @selector(setValue:forUndefinedKey:), (IMP)setundef, "v@:@@"); objc_registerClassPair(c); return c; }
static NSMutableArray *keep;
static id load(NSString *n, NSString *cls, NSArray **top) { id o = [[objc_getClass(cls.UTF8String) alloc] init]; NSArray *t = nil;
    NSNib *nib = [[NSNib alloc] initWithNibData:[NSData dataWithContentsOfFile:[MXResourceBundle pathForResource:n ofType:@"nib"]] bundle:MXResourceBundle];
    @try { [nib instantiateWithOwner:o topLevelObjects:&t]; } @catch (NSException *e) { printf("%s: %s\n", n.UTF8String, e.reason.UTF8String); } if (t) [keep addObject:t]; [keep addObject:o]; *top = t; return o; }
static NSView *biggest(NSArray *t) { NSView *b = nil; for (id o in t) { NSView *v = [o isKindOfClass:NSWindow.class] ? [o contentView] : [o isKindOfClass:NSView.class] ? o : nil; if (v && (!b || v.bounds.size.width * v.bounds.size.height > b.bounds.size.width * b.bounds.size.height)) b = v; } return b; }
static void png(NSView *v, NSString *p) { NSRect r = v.bounds; NSBitmapImageRep *b = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:r.size.width pixelsHigh:r.size.height bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [v cacheDisplayInRect:r toBitmapImageRep:b]; [[b representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:p atomically:YES]; }
static NSView *find(NSView *v, NSString *c) { if ([NSStringFromClass(v.class) isEqualToString:c]) return v; for (NSView *s in v.subviews) { NSView *f = find(s, c); if (f) return f; } return nil; }
int main(int c, char **v) { @autoreleasepool { if (c < 3) return 1; [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited]; keep = NSMutableArray.new;
    for (size_t i = 0; i < sizeof CL / sizeof *CL; i++) make(CL[i][0], 0);
    [NSValueTransformer setValueTransformer:[[objc_getClass("MXDisplayNameForSampleRateTransformer") alloc] init] forName:@"DisplayNameForSampleRate"];
    MXResourceBundle = [NSBundle bundleWithPath:@(v[1])]; NSString *out = @(v[2]); NSArray *t;
    NSDictionary *own = @{@"StereoCartridgeView": @"MXMixerControllerProFire2626", @"MasterMixCartridge": @"MXMixerControllerProFire2626", @"LabelCartridgeView": @"MXMixerControllerProFire2626", @"RouterView": @"MXRouterController", @"HardwareSettingsView": @"MXHardwareSettingsController"};
    for (NSString *n in own) { load(n, own[n], &t); NSView *b = biggest(t); if (b) png(b, [NSString stringWithFormat:@"%@/%@.png", out, n]); }
    int rows = c > 3 ? atoi(v[3]) : 2; // visible Aux rows
    NSDictionary *dev = [NSDictionary dictionaryWithContentsOfFile:[MXResourceBundle pathForResource:@"ProFire 2626" ofType:@"plist" inDirectory:@"Devices"]];
    NSDictionary *def = [NSDictionary dictionaryWithContentsOfFile:[MXResourceBundle pathForResource:@"ProFire 2626 factory settings" ofType:@"plist" inDirectory:@"Devices"]];
    id (^mut)(id) = ^id(id o) { return CFBridgingRelease(CFPropertyListCreateDeepCopy(NULL, (CFPropertyListRef)o, kCFPropertyListMutableContainers)); }; id set = mut(def); [keep addObject:set];
    load(@"MixerView", @"MXMixerControllerProFire2626", &t); NSView *mix = biggest(t), *bg = find(mix, @"MXMixerBackgroundView"); NSRect mf = mix.frame; mf.size.height -= 43 * (7 - rows); mix.frame = mf; NSRect bf = bg.frame; bf.origin.y = 4; bg.frame = bf; NSView *cv = [keep.lastObject valueForKeyPath:@"fTabViewItemInstance.fCartridgesView"]; printf("cartridges view %s\n", NSStringFromRect(cv.frame).UTF8String); [mix addSubview:bg positioned:NSWindowBelow relativeTo:cv]; bf = cv.frame; bf.origin.y = 0; cv.frame = bf;
    [bg setValue:@(rows) forKey:@"auxRowCount"]; CGFloat x = 0;
    for (int i = 0; i < 11; i++) { NSString *n = i < 9 ? @"StereoCartridgeView" : i == 9 ? @"LabelCartridgeView" : @"MasterMixCartridge"; id o = load(n, @"MXMixerControllerProFire2626", &t); id k = [o valueForKey:@"fCartridgeInstance"]; NSView *b = [k view]; if (i % 9 == 0 || i == 10) printf("%s k=%s view=%s\n", n.UTF8String, object_getClassName(k), b ? NSStringFromRect(b.frame).UTF8String : "nil");
        if (i < 9) { [k setValue:dev[@"channels"][i] forKey:@"channelConstants"]; [k setValue:set[@"channelPairs"][i] forKey:@"channelSettings"]; }
        if (i == 10) { [k setValue:set[@"masterMixPair"] forKey:@"channelSettings"]; [k setValue:dev[@"monitorOut"] forKey:@"channelConstants"]; }
        if (i != 9) [k setValue:set[@"generalSettings"] forKey:@"deviceSettings"];
        [k setValue:@(rows) forKey:@"auxRowCount"]; NSRect f = b.frame; f.origin = NSMakePoint(x, 0); b.frame = f; [cv addSubview:b]; if (!i) for (NSView *q in b.subviews) if ([q.className containsString:@"Label"]) printf("label %s\n", NSStringFromRect(q.frame).UTF8String); x += f.size.width; }
    // original -idealWindowFrame: view + (20, 75) including a 22 px title bar
    NSArray *tabs = @[@"Mixer", @"Router", @"Settings", @"About"]; load(@"RouterView", @"MXRouterController", &t); NSView *rv = biggest(t); load(@"HardwareSettingsView", @"MXHardwareSettingsController", &t); NSView *hv = biggest(t); NSArray *views = @[mix, rv, hv];
    for (int k = 0; k < 3; k++) { load(@"DeviceWindow", @"MXPanelWindowController", &t); NSView *w = biggest(t); NSTabView *tv = (id)find(w, @"MXTabView"); NSSize z = [views[k] frame].size; [w.window setContentSize:NSMakeSize(z.width + 20, z.height + 53)];
        for (NSTabViewItem *i in tv.tabViewItems.copy) [tv removeTabViewItem:i];
        for (int j = 0; j < 4; j++) { NSTabViewItem *it = [[NSTabViewItem alloc] initWithIdentifier:tabs[j]]; it.label = tabs[j]; it.view = j == k ? views[k] : [NSView new]; [tv addTabViewItem:it]; } [tv selectTabViewItemAtIndex:k];
        printf("%s window %s tab %s view %s\n", [tabs[k] UTF8String], NSStringFromRect(w.frame).UTF8String, NSStringFromRect(tv.frame).UTF8String, NSStringFromRect([views[k] frame]).UTF8String);
        png(w, [out stringByAppendingFormat:@"/Window-%@.png", tabs[k]]); [keep addObject:w]; }
} return 0; }
