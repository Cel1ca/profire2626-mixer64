// Theme helpers rebuilt from the original i386 panel (see NOTE.md).
#import <Cocoa/Cocoa.h>
enum { MXStyleSelected = 1, MXStylePressed = 2, MXStyleDisabled = 4, MXStyleMenuInvalid = 8 };
NSColor *MXWhite(int intensity);
// Old compositeToPoint: point is the lower-left corner on screen, image always upright.
void MXComposite(NSImage *image, NSPoint p, CGFloat alpha);
void MXGroupBackground(NSRect r, CGFloat radius);
@interface NSFont (MXTheme)
+ (NSFont *)primaryThemeFont; + (NSFont *)tinyThemeFont; + (NSFont *)smallControlThemeFont;
+ (NSFont *)sectionHeadingThemeFont; + (NSFont *)controlThemeFont; + (NSFont *)tabLabelThemeFont;
@end
@interface NSString (MXTheme)
- (NSAttributedString *)mxFont:(NSFont *)f color:(NSColor *)c center:(BOOL)center;
- (NSAttributedString *)themeControlTitleAttributedString;
- (NSAttributedString *)themeSmallTextAttributedStringWithStyle:(int)style;
- (NSAttributedString *)themeMenuTextAttributedStringWithStyle:(int)style;
- (NSAttributedString *)themeSectionHeaderAttributedString;
- (NSAttributedString *)themePopUpLabelAttributedStringWithStyle:(int)style;
- (NSAttributedString *)themeTabLabelAttributedStringWithStyle:(int)style;
@end
@interface NSImage (MXTheme)
+ (NSImage *)themeImageNamed:(NSString *)name;
@end
@interface MXThemeElement : NSObject
- (instancetype)initWithBaseName:(NSString *)name;
- (void)setVariant:(NSString *)v inheritsFromVariant:(NSString *)p;
- (void)drawVariant:(NSString *)v inRect:(NSRect)r inView:(NSView *)view alpha:(CGFloat)a;
@end
extern NSBundle *MXResourceBundle;
