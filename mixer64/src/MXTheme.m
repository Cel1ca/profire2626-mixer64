#import "MXTheme.h"
NSBundle *MXResourceBundle;
NSColor *MXWhite(int i) { return [NSColor colorWithDeviceWhite:i / 255.0 alpha:1]; }
void MXComposite(NSImage *im, NSPoint p, CGFloat a) {
    NSSize s = im.size;
    NSRect r = NSMakeRect(p.x, [NSGraphicsContext currentContext].isFlipped ? p.y - s.height : p.y, s.width, s.height);
    [im drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:a respectFlipped:YES hints:nil];
}
static NSBezierPath *rr(NSRect r, CGFloat k) { return [NSBezierPath bezierPathWithRoundedRect:r xRadius:k yRadius:k]; }
void MXGroupBackground(NSRect r, CGFloat k) {
    [[NSColor grayColor] set]; [rr(r, k) fill];
    [MXWhite(77) set]; [rr(NSInsetRect(r, 1, 1), k) fill];
}
@implementation NSFont (MXTheme)
+ (NSFont *)primaryThemeFont { static NSFont *f; if (!f) f = [NSFont fontWithName:@"Trebuchet MS Bold" size:11] ?: [NSFont fontWithName:@"TrebuchetMS-Bold" size:11] ?: [NSFont fontWithName:@"Helvetica" size:11]; return f; }
+ (NSFont *)mxSize:(CGFloat)s { return [NSFontManager.sharedFontManager convertFont:self.primaryThemeFont toSize:s]; }
+ (NSFont *)tinyThemeFont { return [self mxSize:8]; }
+ (NSFont *)smallControlThemeFont { return [self mxSize:9]; }
+ (NSFont *)sectionHeadingThemeFont { return [NSFontManager.sharedFontManager convertFont:self.primaryThemeFont toHaveTrait:NSBoldFontMask]; }
+ (NSFont *)controlThemeFont { return self.primaryThemeFont; }
+ (NSFont *)tabLabelThemeFont { return [self mxSize:12]; }
@end
static NSColor *textColor(int style) { return style & MXStyleDisabled ? MXWhite(135) : MXWhite(255); }
@implementation NSString (MXTheme)
// Original default: uppercase everything except tab and menu-unrelated labels, then restore unit names.
- (NSString *)themeCommonTransform { NSMutableString *m = [self.uppercaseString mutableCopy]; for (NSString *u in @[@"ADAT", @"S/PDIF", @"SMUX", @"kHz"]) [m replaceOccurrencesOfString:u withString:u options:NSCaseInsensitiveSearch range:NSMakeRange(0, m.length)]; return m; }
- (NSAttributedString *)mxFont:(NSFont *)f color:(NSColor *)c center:(BOOL)center {
    NSMutableDictionary *d = [@{NSFontAttributeName: f, NSForegroundColorAttributeName: c} mutableCopy];
    if (center) { NSMutableParagraphStyle *p = [NSParagraphStyle.defaultParagraphStyle mutableCopy]; p.alignment = NSTextAlignmentCenter; d[NSParagraphStyleAttributeName] = p; }
    return [[NSAttributedString alloc] initWithString:[self themeCommonTransform] attributes:d];
}
- (NSAttributedString *)themeControlTitleAttributedString { return [self mxFont:NSFont.controlThemeFont color:MXWhite(255) center:NO]; }
- (NSAttributedString *)themeSmallTextAttributedStringWithStyle:(int)s { return [self mxFont:NSFont.tinyThemeFont color:textColor(s) center:YES]; }
- (NSAttributedString *)themeMenuTextAttributedStringWithStyle:(int)s { return [self mxFont:s & MXStyleMenuInvalid ? [NSFontManager.sharedFontManager convertFont:NSFont.controlThemeFont toHaveTrait:NSItalicFontMask] : NSFont.controlThemeFont color:textColor(s) center:YES]; }
- (NSAttributedString *)themePopUpLabelAttributedStringWithStyle:(int)s { return [self mxFont:NSFont.controlThemeFont color:textColor(s) center:YES]; }
- (NSAttributedString *)themeSectionHeaderAttributedString {
    return [[NSAttributedString alloc] initWithString:[self themeCommonTransform] attributes:@{NSFontAttributeName: NSFont.sectionHeadingThemeFont, NSForegroundColorAttributeName: MXWhite(255), NSUnderlineStyleAttributeName: @1}];
}
- (NSAttributedString *)themeTabLabelAttributedStringWithStyle:(int)s {
    BOOL pressed = s & MXStylePressed, disabled = s & MXStyleDisabled;
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    if (s & MXStyleSelected) {
        d[NSFontAttributeName] = [NSFontManager.sharedFontManager convertFont:NSFont.tabLabelThemeFont toHaveTrait:NSBoldFontMask];
        d[NSForegroundColorAttributeName] = MXWhite(240);
        if (!disabled) { NSShadow *h = [NSShadow new]; h.shadowBlurRadius = 2; h.shadowColor = pressed ? NSColor.whiteColor : NSColor.cyanColor; h.shadowOffset = NSMakeSize(1, 1); d[NSShadowAttributeName] = h; }
    } else {
        int i = pressed ? 240 : 180; if (disabled) i = (i + 216) & 0xff;
        d[NSFontAttributeName] = NSFont.tabLabelThemeFont; d[NSForegroundColorAttributeName] = MXWhite(i & 0xfc);
    }
    return [[NSAttributedString alloc] initWithString:self attributes:d];
}
@end
@implementation NSImage (MXTheme)
+ (NSImage *)themeImageNamed:(NSString *)n { NSImage *i = [NSImage imageNamed:n]; return i ?: [(MXResourceBundle ?: NSBundle.mainBundle) imageForResource:n]; }
@end
@interface MXLeftRightCappedImage : NSObject { @public NSImage *l, *m, *r; MXLeftRightCappedImage *parent; } @end
@implementation MXLeftRightCappedImage
- (instancetype)initWithBaseName:(NSString *)b variantName:(NSString *)v {
    if ((self = [super init])) {
        NSString *s = [v isEqualToString:@"base"] || !v.length ? @"" : [@"-" stringByAppendingString:v];
        l = [NSImage themeImageNamed:[NSString stringWithFormat:@"%@-left-cap%@", b, s]];
        m = [NSImage themeImageNamed:[NSString stringWithFormat:@"%@-interior%@", b, s]];
        r = [NSImage themeImageNamed:[NSString stringWithFormat:@"%@-right-cap%@", b, s]];
    } return self;
}
- (NSImage *)left { return l ?: parent.left; } - (NSImage *)mid { return m ?: parent.mid; } - (NSImage *)right { return r ?: parent.right; }
- (void)drawRect:(NSRect)q inView:(NSView *)view alpha:(CGFloat)a {
    NSImage *L = self.left, *M = self.mid, *R = self.right; if (!L || !M || !R) return;
    CGFloat h = MAX(MAX(L.size.height, M.size.height), R.size.height); BOOL f = view.isFlipped;
    CGFloat (^y)(NSImage *) = ^CGFloat(NSImage *i) { CGFloat d = h - i.size.height; return q.origin.y + (f ? h - d : d); };
    MXComposite(L, NSMakePoint(q.origin.x, y(L)), a);
    NSRect in = NSMakeRect(q.origin.x + L.size.width, q.origin.y, q.size.width - L.size.width - R.size.width, q.size.height);
    [NSGraphicsContext saveGraphicsState]; [NSBezierPath clipRect:in];
    for (CGFloat x = in.origin.x; x < NSMaxX(in); x += M.size.width) MXComposite(M, NSMakePoint(x, y(M)), a);
    [NSGraphicsContext restoreGraphicsState];
    MXComposite(R, NSMakePoint(NSMaxX(in), y(R)), a);
}
@end
@implementation MXThemeElement { NSString *base; NSMutableDictionary *variants; }
- (instancetype)initWithBaseName:(NSString *)n { if ((self = [super init])) { base = [n copy]; variants = [NSMutableDictionary new]; } return self; }
- (MXLeftRightCappedImage *)variant:(NSString *)n { n = n.length ? n : @"base"; return variants[n] ?: (variants[n] = [[MXLeftRightCappedImage alloc] initWithBaseName:base variantName:n]); }
- (void)setVariant:(NSString *)v inheritsFromVariant:(NSString *)p { [self variant:v]->parent = [self variant:p]; }
- (void)drawVariant:(NSString *)v inRect:(NSRect)r inView:(NSView *)w alpha:(CGFloat)a { [[self variant:v] drawRect:r inView:w alpha:a]; }
@end
