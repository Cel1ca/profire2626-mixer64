// Strip controllers. The nibs already bind every control to selection.<key> of these object controllers.
#import "MXTheme.h"
#import <objc/runtime.h>
// Modern NSNib only connects outlets that have a setter or ivar, so setF<Name>: is created on demand
// and the value kept in a per-object dictionary, readable by KVC as f<Name>.
static char kOutlets;
NSMutableDictionary *MXOutlets(id o) { NSMutableDictionary *d = objc_getAssociatedObject(o, &kOutlets); if (!d) { d = [NSMutableDictionary new]; objc_setAssociatedObject(o, &kOutlets, d, OBJC_ASSOCIATION_RETAIN); } return d; }
static void setOutlet(id self, SEL c, id v) { NSString *k = NSStringFromSelector(c); k = [@"f" stringByAppendingString:[k substringWithRange:NSMakeRange(4, k.length - 5)]]; if (v) MXOutlets(self)[k] = v; else [MXOutlets(self) removeObjectForKey:k]; }
BOOL MXResolveOutlet(Class cls, SEL c) { const char *n = sel_getName(c); size_t l = strlen(n); if (l < 7 || strncmp(n, "setF", 4) || !isupper(n[4]) || strchr(n, ':') != n + l - 1) return NO; return class_addMethod(cls, c, (IMP)setOutlet, "v@:@"); }
@interface MXTabItemController : NSResponder @end
@implementation MXTabItemController
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; }
- (NSView *)rootView { return MXOutlets(self)[@"fRootView"]; }
@end
@interface MXMixerController : MXTabItemController @end
@implementation MXMixerController @end
@interface MXMixerControllerProFire2626 : MXMixerController @end
@implementation MXMixerControllerProFire2626 @end
@interface MXCartridgeController : NSObject
- (NSView *)view; - (NSArray *)auxRowPrefixes;
@end
@implementation MXCartridgeController
+ (BOOL)resolveInstanceMethod:(SEL)c { return MXResolveOutlet(self, c) || [super resolveInstanceMethod:c]; }
- (id)valueForUndefinedKey:(NSString *)k { return MXOutlets(self)[k]; }
- (NSView *)view { return MXOutlets(self)[@"fCartridgeView"]; }
- (NSArray *)auxRowPrefixes { return @[]; }
// Hides rows n+1...7 and slides everything above them down, 43 px per row.
- (void)setAuxRowCount:(int)n {
    if (n >= 7) return; CGFloat top = -1; NSMutableArray *gone = [NSMutableArray array];
    for (NSString *k in MXOutlets(self)) for (NSString *p in self.auxRowPrefixes) if ([k hasPrefix:p]) {
        int row = [k substringFromIndex:p.length].intValue; NSView *v = MXOutlets(self)[k];
        if (row > n && row <= 7 && [v isKindOfClass:NSView.class]) { [gone addObject:v]; v.hidden = YES; top = MAX(top, NSMaxY(v.frame)); } }
    for (NSView *v in self.view.subviews) if (v.frame.origin.y > top - 4 && ![gone containsObject:v] && top > 0) { NSRect f = v.frame; f.origin.y -= 43 * (7 - n); v.frame = f; }
}
@end
@interface MXCartridgeControllerProFire2626 : MXCartridgeController @end
@implementation MXCartridgeControllerProFire2626 @end
@interface MXChannelStripController : MXCartridgeControllerProFire2626 @end
@implementation MXChannelStripController
- (NSArray *)auxRowPrefixes { return @[@"fAux"]; }
- (NSString *)type { return [self valueForKeyPath:@"fChannelConstants.content.left.type"]; }
- (BOOL)shouldHideDivider { return NO; }
- (NSDictionary *)channelDictionary { return [MXOutlets(self)[@"fChannelConstants"] content]; }
- (void)setChannelConstants:(NSDictionary *)d { [self willChangeValueForKey:@"channelDictionary"]; [MXOutlets(self)[@"fChannelConstants"] setContent:d]; [self didChangeValueForKey:@"channelDictionary"]; }
- (void)setChannelSettings:(id)d { [MXOutlets(self)[@"fChannelSettings"] setContent:d]; }
- (void)setDeviceSettings:(id)d { [MXOutlets(self)[@"fDeviceSettings"] setContent:d]; }
- (void)awakeFromNib { NSImage *i = [NSImage themeImageNamed:@"input-popup"]; for (NSString *k in @[@"fInputSelectorL", @"fInputSelectorR"]) if (MXOutlets(self)[k]) [MXOutlets(self)[k] performSelector:@selector(setMxImage:) withObject:i]; }
@end
@interface MXMasterCartridgeController : MXChannelStripController @end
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
