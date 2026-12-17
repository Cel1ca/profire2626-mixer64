// Drawing classes of the original panel, same names so its nib files load unchanged.
#import "MXTheme.h"
#define FLIP(v) - (BOOL)isFlipped { return v; }
static const float kMeterDB[7] = {-64, -50, -30, -20, -10, -3, 0}, kFaderDB[8] = {-84, -70, -50, -30, -20, -10, -3, 0};

@interface MXSimpleColorView : NSView { NSColor *c; } @end
@implementation MXSimpleColorView
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) c = [d decodeObjectForKey:@"MXSimpleColorViewColor"] ?: MXWhite(51); return self; }
- (BOOL)isOpaque { return YES; }
- (void)drawRect:(NSRect)r { [c set]; NSRectFill(r); }
@end

@interface MXGroupBox : NSView { NSColor *stroke, *fill; } @end
@implementation MXGroupBox
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) { stroke = [d decodeObjectForKey:@"MXStrokeColor"]; fill = [d decodeObjectForKey:@"MXFillColor"]; } return self; }
- (void)drawRect:(NSRect)x { NSRect r = self.bounds; [(stroke ?: NSColor.grayColor) set]; [[NSBezierPath bezierPathWithRoundedRect:r xRadius:4 yRadius:4] fill]; [(fill ?: MXWhite(77)) set]; [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(r, 1, 1) xRadius:4 yRadius:4] fill]; }
@end
@interface MXElementGroupBox : MXGroupBox @end
@implementation MXElementGroupBox @end
@interface MXKnobGroupBox : NSView @end
@implementation MXKnobGroupBox
- (void)drawRect:(NSRect)x { MXGroupBackground(self.bounds, 18); }
@end

@interface MXBox : NSBox @end
@implementation MXBox
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d]) && self.boxType == NSBoxSeparator) { NSRect f = self.frame; if (f.size.height > f.size.width) f.size.width = 2; else f.size.height = 2; self.frame = f; } return self; }
- (void)drawRect:(NSRect)x {
    if (self.boxType != NSBoxSeparator) { [super drawRect:x]; return; }
    NSRect a = self.bounds, b; if (a.size.height > a.size.width) { a.size.width = 1; b = NSOffsetRect(a, 1, 0); } else { a.size.height = 1; b = NSOffsetRect(a, 0, 1); }
    [MXWhite(77) set]; [NSBezierPath fillRect:NSIntegralRect(a)]; [MXWhite(51) set]; [NSBezierPath fillRect:NSIntegralRect(b)];
}
@end

#pragma mark text
@interface MXThemeTextField : NSTextField @end
@implementation MXThemeTextField
- (int)mxStyle { return self.isEnabled ? 0 : MXStyleDisabled; }
- (NSAttributedString *)mxTitle { return self.stringValue.themeControlTitleAttributedString; }
- (void)resetThemeFont { self.attributedStringValue = [self mxTitle]; }
- (void)awakeFromNib { [super awakeFromNib]; [self resetThemeFont]; }
- (void)setEnabled:(BOOL)e { [super setEnabled:e]; [self resetThemeFont]; }
@end
@interface MXSmallThemeTextField : MXThemeTextField @end
@implementation MXSmallThemeTextField - (NSAttributedString *)mxTitle { return [self.stringValue themeSmallTextAttributedStringWithStyle:[self mxStyle]]; } @end
@interface MXSmallThemeInertTextField : MXThemeTextField @end
@implementation MXSmallThemeInertTextField - (NSAttributedString *)mxTitle { return [self.stringValue themeSmallTextAttributedStringWithStyle:MXStyleDisabled]; } @end
@interface MXThemeSectionHeaderTextField : MXThemeTextField @end
@implementation MXThemeSectionHeaderTextField - (NSAttributedString *)mxTitle { return self.stringValue.themeSectionHeaderAttributedString; } @end
@interface MXThemePopUpLabelTextField : MXThemeTextField @end
@implementation MXThemePopUpLabelTextField - (NSAttributedString *)mxTitle { return [self.stringValue themePopUpLabelAttributedStringWithStyle:[self mxStyle]]; } @end

@interface MXChannelLabelTextFieldCell : NSTextFieldCell @end
@implementation MXChannelLabelTextFieldCell
- (void)mxSetup { self.editable = NO; self.selectable = NO; self.textColor = NSColor.whiteColor; self.font = NSFont.smallControlThemeFont; self.focusRingType = NSFocusRingTypeNone; self.drawsBackground = NO; }
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) [self mxSetup]; return self; }
- (void)drawWithFrame:(NSRect)f inView:(NSView *)v {
    if (self.isEditable) { [NSColor.whiteColor set]; [[NSBezierPath bezierPathWithRoundedRect:f xRadius:4 yRadius:4] fill]; } else MXGroupBackground(f, 4);
    [self drawInteriorWithFrame:NSOffsetRect(f, 0, 3) inView:v];
}
- (NSText *)setUpFieldEditorAttributes:(NSText *)t { t = [super setUpFieldEditorAttributes:t]; if ([t isKindOfClass:NSTextView.class]) ((NSTextView *)t).textContainerInset = NSMakeSize(0, 3); t.drawsBackground = NO; return t; }
@end
@interface MXChannelLabelTextField : NSTextField { NSString *oldName; } @end
@implementation MXChannelLabelTextField
+ (Class)cellClass { return MXChannelLabelTextFieldCell.class; }
- (instancetype)initWithCoder:(NSCoder *)d {
    if ([d isKindOfClass:NSKeyedUnarchiver.class]) { NSString *n = NSStringFromClass(NSTextField.cellClass); NSKeyedUnarchiver *k = (id)d; Class old = [k classForClassName:n];
        [k setClass:MXChannelLabelTextFieldCell.class forClassName:n]; self = [super initWithCoder:d]; [k setClass:old forClassName:n]; NSRect f = self.frame; f.size.height = 21; self.frame = f; return self; }
    return [super initWithCoder:d];
}
// One click renames the channel; Return or a click elsewhere keeps the name, Esc puts the old one back.
- (void)mouseDown:(NSEvent *)e { if (self.isEditable) { [super mouseDown:e]; return; } oldName = self.stringValue; self.editable = self.selectable = YES; self.textColor = NSColor.blackColor; [self.window makeFirstResponder:self]; self.needsDisplay = YES; }
- (void)textDidEndEditing:(NSNotification *)n { [super textDidEndEditing:n]; [self mxDone]; }
- (void)mxDone { self.editable = self.selectable = NO; self.textColor = NSColor.whiteColor; self.needsDisplay = YES; if (self.window.firstResponder == self || [self currentEditor]) [self.window makeFirstResponder:nil]; }
- (void)cancelOperation:(id)x { [self abortEditing]; self.stringValue = oldName ?: @""; [self mxDone]; }
@end
// Box is 21 px high: -[MXChannelStripController awakeFromNib] sets 0x41a80000 over the 17 px of the nib.
@interface MXStaticChannelLabelTextField : MXChannelLabelTextField @end
@implementation MXStaticChannelLabelTextField - (void)mouseDown:(NSEvent *)e {} @end

#pragma mark buttons
@interface MXButtonCell : NSButtonCell { NSColor *hl; } @end
@implementation MXButtonCell
- (void)resetThemeFont { self.attributedTitle = self.title.themeControlTitleAttributedString; }
- (void)setTitle:(NSString *)t { [super setTitle:t]; [self resetThemeFont]; }
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) { hl = [d decodeObjectForKey:@"MXHighlightColor"]; if (self.bezelStyle == NSBezelStyleRegularSquare) [self resetThemeFont]; } return self; }
- (NSColor *)highlightColor { return hl ?: [NSColor colorWithDeviceRed:0 green:.1 blue:.85 alpha:self.isEnabled ? 1 : .4]; }
- (void)mxPush:(NSRect)f inView:(NSView *)v radius:(CGFloat)k {
    f = NSOffsetRect(f, .5, .5); CGFloat h = f.size.height, in = k <= 6 ? 2 : (h < 19 ? 3 : 5);
    NSRect b = NSInsetRect(f, in, in); if (h >= 19 && b.size.height > 19) b.size.height = 19;
    CGFloat g = b.size.height * .5; NSRect gloss = NSInsetRect(NSMakeRect(b.origin.x, b.origin.y - (g * .2 + 1), b.size.width, g), 4, 0);
    BOOL on = self.isEnabled; CGFloat a = on ? 1 : .4;
    [NSGraphicsContext saveGraphicsState];
    [NSColor.grayColor set]; [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(b, -1, -1) xRadius:k yRadius:k] stroke];
    [[NSBezierPath bezierPathWithRoundedRect:b xRadius:k yRadius:k] addClip];
    NSColor *s, *e, *dark = [NSColor colorWithDeviceWhite:0 alpha:a];
    BOOL state = self.state == NSControlStateValueOn && self.showsStateBy != 0;
    if (self.isHighlighted || state) { CGFloat x = self.isHighlighted ? .55 : .75, y = self.isHighlighted ? .05 : .25; s = [[self highlightColor] blendedColorWithFraction:x ofColor:dark]; e = [[self highlightColor] blendedColorWithFraction:y ofColor:dark]; }
    else s = e = dark;
    [[[NSGradient alloc] initWithStartingColor:s endingColor:e] drawInRect:b angle:90];
    [[NSBezierPath bezierPathWithRoundedRect:gloss xRadius:k yRadius:k] addClip];
    [[[NSGradient alloc] initWithStartingColor:[NSColor colorWithDeviceWhite:1 alpha:.55 * a] endingColor:[NSColor colorWithDeviceWhite:1 alpha:.15 * a]] drawInRect:gloss angle:90];
    [NSGraphicsContext restoreGraphicsState];
    if (self.imagePosition != NSNoImage && self.image) { [self drawImage:self.image withFrame:b inView:v]; return; }
    NSMutableAttributedString *t = [self.attributedTitle mutableCopy]; [t addAttribute:NSForegroundColorAttributeName value:[NSColor colorWithDeviceWhite:.9 alpha:a] range:NSMakeRange(0, t.length)];
    NSSize z = t.size; [t drawAtPoint:NSMakePoint(NSMidX(b) - z.width / 2, NSMidY(b) - z.height / 2)];
}
- (void)drawWithFrame:(NSRect)f inView:(NSView *)v {
    NSUInteger b = self.bezelStyle;
    if (b == 1 || b == 7 || b == 8 || b == 11) [self mxPush:f inView:v radius:b == 1 || b == 11 ? 9.5 : 4]; else [super drawWithFrame:f inView:v];
}
@end
@interface MXButtonCellWithoutThemeTransform : MXButtonCell @end
@implementation MXButtonCellWithoutThemeTransform @end
@interface MXButton : NSButton @end
@implementation MXButton @end
@interface MXLightedButtonCell : NSButtonCell @end
@implementation MXLightedButtonCell
- (void)setState:(NSInteger)s {
    NSString *n = [self.image.name componentsSeparatedByString:@"-"].firstObject;
    if (n.length) { NSImage *i = [NSImage themeImageNamed:[n stringByAppendingString:s == 0 ? @"-dim" : s == -1 ? @"-half-lit" : @"-lit"]]; if (i) self.image = i; }
    [super setState:s];
}
@end

#pragma mark knobs and faders
@interface MXLinkedSliderView : NSSlider
@property (nonatomic, weak) IBOutlet MXLinkedSliderView *fLinkedSlider;
@property (nonatomic) BOOL linkActive;
- (void)resetLinkOffset; - (void)updateToolTip; - (void)mxUserSetValue:(double)v;
@end
// Linked pairs keep their distance: linkOffset = own value - partner value, taken when the link goes on.
@implementation MXLinkedSliderView { BOOL linkActive; double linkOffset; }
- (void)resetLinkOffset { linkOffset = 0; }
- (BOOL)linkActive { return linkActive; }
- (void)setLinkActive:(BOOL)b { linkActive = b; linkOffset = b && self.fLinkedSlider ? self.doubleValue - self.fLinkedSlider.doubleValue : 0; }
- (void)setNilValueForKey:(NSString *)k { if ([k isEqualToString:@"linkActive"]) self.linkActive = NO; else [super setNilValueForKey:k]; }
- (void)setDoubleValue:(double)v { [super setDoubleValue:v]; [self updateToolTip]; }
- (void)setObjectValue:(id)v { [super setObjectValue:v]; [self updateToolTip]; }
- (void)updateToolTip {}
- (void)mxSend { [self sendAction:self.action to:self.target]; }
// A value set by the user: also moves the linked partner. The original does it in every setter; values
// coming from the settings already carry both sides, so here only the mouse does.
- (void)mxUserSetValue:(double)v {
    self.doubleValue = v; self.needsDisplay = YES; [self mxSend]; if (!linkActive) return;
    MXLinkedSliderView *p = self.fLinkedSlider; if (!p) return;
    p.doubleValue = MAX(p.minValue, MIN(p.maxValue, v - linkOffset)); p.needsDisplay = YES; [p mxSend];
}
@end
@interface MXKnobCell : NSSliderCell @end
@implementation MXKnobCell
- (BOOL)mxDual { return NO; }
- (void)drawWithFrame:(NSRect)f inView:(NSView *)v {
    BOOL dual = [self mxDual]; CGFloat a = ((NSControl *)v).isEnabled ? 1 : .55; NSImage *plain = [NSImage themeImageNamed:@"pan-knob-unadorned.png"];
    if (dual && self.intValue == 0) { MXComposite([NSImage themeImageNamed:@"pan-knob-centered.png"], f.origin, a); return; }
    CGFloat R = plain.size.width * .5; NSPoint c = NSMakePoint(f.origin.x + R, f.origin.y + plain.size.height - R);
    MXComposite(plain, f.origin, a);
    double ang = (self.maxValue - self.intValue) / (self.maxValue - self.minValue) * 260 - 40, t = ang * M_PI / 180;
    [NSGraphicsContext saveGraphicsState]; [NSColor.blackColor set];
    NSBezierPath *p = NSBezierPath.bezierPath; p.lineWidth = 2.5; p.lineCapStyle = NSLineCapStyleRound;
    [p moveToPoint:NSMakePoint(c.x + .1 * R * cos(t), c.y + .1 * R * sin(t))]; [p lineToPoint:NSMakePoint(c.x + .6 * R * cos(t), c.y + .6 * R * sin(t))]; [p stroke];
    double s, e;
    if (!dual) { s = ang - (ang + 40) / 123 * 7; e = 220; }
    else if (ang > 97) { s = 90; e = ang + (220 - ang) / 123 * 7; }
    else if (ang > 83) { s = ang - 7; e = ang + 7; }
    else { s = ang - (ang + 40) / 123 * 7; e = 90; }
    NSBezierPath *q = NSBezierPath.bezierPath; [q moveToPoint:c]; [q appendBezierPathWithArcWithCenter:c radius:R startAngle:s endAngle:e]; [q lineToPoint:c]; [q addClip];
    MXComposite([NSImage themeImageNamed:dual ? @"pan-knob-dual-gradient.png" : @"pan-knob-single-gradient.png"], f.origin, a);
    [NSGraphicsContext restoreGraphicsState];
}
@end
@interface MXPanKnobCell : MXKnobCell @end
@implementation MXPanKnobCell - (BOOL)mxDual { return YES; } @end
@interface MXAuxKnobCell : MXKnobCell @end
@implementation MXAuxKnobCell @end
@interface MXKnobView : MXLinkedSliderView @end
@implementation MXKnobView
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) { NSRect f = self.frame; f.size = NSMakeSize(36, 36); self.frame = f; } return self; }
FLIP(NO)
- (void)drawRect:(NSRect)r { [self.cell drawWithFrame:self.bounds inView:self]; }
- (void)updateToolTip { self.toolTip = [NSString stringWithFormat:@"%+d", self.intValue]; }
- (int)mxZero { return 0; }
- (void)mxReset { if (self.intValue != [self mxZero]) [self mxUserSetValue:[self mxZero]]; }
- (int)mxDivisor { return 2; }
// Drag up/right to increase; default MXKnobViewTrackAxis 1 = vertical only, 2 = horizontal only, else both added.
- (void)mouseDown:(NSEvent *)e {
    if (!self.isEnabled) return; NSPoint s = e.locationInWindow, q = [self convertPoint:s fromView:nil]; CGFloat R = [NSImage themeImageNamed:@"pan-knob-unadorned.png"].size.width * .5;
    if (hypot(q.x - R, q.y - (self.bounds.size.height - R)) > R) return;
    if (e.modifierFlags & NSEventModifierFlagOption) { [self mxReset]; return; }
    NSInteger axis = [NSUserDefaults.standardUserDefaults integerForKey:@"MXKnobViewTrackAxis"]; int start = self.intValue;
    for (;;) {
        NSEvent *n = [self.window nextEventMatchingMask:NSEventMaskLeftMouseUp | NSEventMaskLeftMouseDragged]; if (!n) return;
        if (n.type == NSEventTypeLeftMouseUp) { if (n.clickCount == 2) [self mxReset]; return; }
        NSPoint p = n.locationInWindow; int dx = axis == 1 ? 0 : (int)(p.x - s.x), dy = axis == 2 ? 0 : (int)(p.y - s.y);
        int v = start + (dx + dy) / (n.modifierFlags & NSEventModifierFlagControl ? 5 : [self mxDivisor]); v = MAX((int)self.minValue, MIN((int)self.maxValue, v));
        if (v != self.intValue) [self mxUserSetValue:v];
    }
}
@end
@interface MXPanKnobView : MXKnobView @end
@implementation MXPanKnobView - (int)mxDivisor { return 1; } - (int)mxZero { return (self.minValue + self.maxValue) * .5; } @end
@interface MXAuxKnobView : MXKnobView @end
@implementation MXAuxKnobView @end

@interface MXSliderView : MXLinkedSliderView { CGFloat above; BOOL onKnob; } - (CGFloat)faderTopY; @end
@interface MXSliderCell : NSSliderCell @end
@implementation MXSliderView
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) above = [d decodeFloatForKey:@"MXHeightAboveUnity"]; return self; }
FLIP(YES)
- (CGFloat)mxRange { return self.bounds.size.height - [NSImage themeImageNamed:@"fadercap.png"].size.height; }
- (CGFloat)faderTopY {
    double v = self.floatValue;
    if (v > 0) return ceil(above * log(fabs(self.maxValue - v) + 1) / log(fabs(self.maxValue)));
    return above + ceil((self.mxRange - above) * log(fabs(v) + 1) / log(fabs(self.minValue)));
}
- (void)drawRect:(NSRect)r {
    NSRect t = NSInsetRect(self.bounds, 0, 14); t.origin.x += t.size.width * .5 + .5; t.size.width = 1;
    NSBezierPath *line = [NSBezierPath bezierPathWithRect:t]; line.lineWidth = 1; [MXWhite(120) set]; for (int i = 0; i < 3; i++) [line stroke];
    t.size.width = .5; t.origin.x += .5; line = [NSBezierPath bezierPathWithRect:t]; [(self.isEnabled ? MXWhite(0) : NSColor.darkGrayColor) set]; for (int i = 0; i < 3; i++) [line fill];
    NSImage *k = [NSImage themeImageNamed:@"fadercap.png"]; CGFloat y = MAX(0, MIN(self.mxRange, [self faderTopY]));
    MXComposite(k, NSMakePoint((self.bounds.size.width - k.size.width) * .5, y + k.size.height), self.isEnabled ? 1 : .55);
}
- (void)updateToolTip { double v = self.floatValue; self.toolTip = v <= self.minValue ? @"-\u221e" : [NSString stringWithFormat:@"%s%.2g dB", v > 0 ? "+" : "", v]; }
// Inverse of faderTopY.
- (double)mxValueAt:(CGFloat)y {
    double v; if (y < above) v = self.maxValue - (pow(10, log10(fabs(self.maxValue)) * y / above) - 1);
    else v = -(pow(10, log10(fabs(self.minValue)) * (y - above) / (self.mxRange - above)) - 1);
    return MAX(self.minValue, MIN(self.maxValue, v));
}
- (void)mxReset { [self mxUserSetValue:0]; if (self.linkActive) { [self resetLinkOffset]; [self.fLinkedSlider resetLinkOffset]; [self.fLinkedSlider mxUserSetValue:0]; } }
- (void)mouseDown:(NSEvent *)e {
    if (!self.isEnabled) return;
    if (e.modifierFlags & NSEventModifierFlagOption) { [self mxReset]; return; }
    if (e.modifierFlags & NSEventModifierFlagControl && self.linkActive) { [self resetLinkOffset]; [self.fLinkedSlider resetLinkOffset]; [self mxUserSetValue:self.doubleValue]; return; }
    BOOL before = onKnob; NSPoint p = [self convertPoint:e.locationInWindow fromView:nil]; NSImage *k = [NSImage themeImageNamed:@"fadercap.png"]; CGFloat range = self.mxRange, top = MAX(0, MIN(range, [self faderTopY]));
    onKnob = NSPointInRect(p, NSMakeRect((self.bounds.size.width - k.size.width) * .5, top, k.size.width, k.size.height));
    if (!onKnob) [self mxUserSetValue:[self mxValueAt:MAX(0, MIN(range, p.y - k.size.height * .5))]];
    CGFloat y0 = e.locationInWindow.y; top = [self faderTopY]; if (range == 0) return;
    for (;;) {
        NSEvent *n = [self.window nextEventMatchingMask:NSEventMaskLeftMouseUp | NSEventMaskLeftMouseDragged]; if (!n) return;
        if (n.type == NSEventTypeLeftMouseUp) { if (n.clickCount >= 2 && before) [self mxReset]; return; }
        CGFloat y = MAX(0, MIN(range, top - (n.locationInWindow.y - y0))); if (y != [self faderTopY]) [self mxUserSetValue:[self mxValueAt:y]];
    }
}
@end
@implementation MXSliderCell @end

#pragma mark meters and scales
@interface MXPeakMeterView : NSView { int seg, hold; float level, holdLevel; NSTimeInterval last, holdStart; BOOL clearHold; }
@property (nonatomic) int peakHoldDelay; @property (nonatomic) BOOL peakHoldClipsOnly; @end
@implementation MXPeakMeterView
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) { level = holdLevel = -64; _peakHoldDelay = 3; } return self; }
- (instancetype)initWithFrame:(NSRect)r { if ((self = [super initWithFrame:r])) { level = holdLevel = -64; _peakHoldDelay = 3; } return self; }
- (void)setNilValueForKey:(NSString *)k {}
static int segment(float dB) { int s = (int)(22 - 22 * log(fabsf(dB) + 1.0) / 4.1588830833596715); return s == 0 && dB > -64 ? 1 : s; } // 22 segments, -64 to 0 dB
- (void)mxSetFloatValue:(float)v at:(NSTimeInterval)now { // falls 13.3 dB/s, the held peak 10 dB/s once its delay (seconds, -1 = forever, 0 = off) is over
    if (!last) last = now; float dt = now - last; last = now;
    if (v < level) level = MAX(v, level - dt / 0.075f); else level = v; level = MAX(level, -64);
    BOOL over = clearHold || (_peakHoldDelay != -1 && now - holdStart >= _peakHoldDelay);
    if (!_peakHoldDelay) holdLevel = -64;
    else if (_peakHoldClipsOnly ? v >= 0 : v > holdLevel) { holdLevel = _peakHoldClipsOnly ? 0 : v; holdStart = now; clearHold = NO; }
    else if (_peakHoldClipsOnly) { if (over || holdLevel < 0) holdLevel = -64; }
    else if (v < holdLevel && over) holdLevel -= dt / 0.1f;
    holdLevel = MAX(holdLevel, -64); int s = segment(level), h = segment(holdLevel); if (s != seg || h != hold) { seg = s; hold = h; self.needsDisplay = YES; }
}
- (void)setFloatValue:(float)v { [self mxSetFloatValue:v at:NSDate.timeIntervalSinceReferenceDate]; }
- (void)clearPeakHold { clearHold = YES; }
- (void)clear { last = holdStart = 0; seg = hold = 0; level = holdLevel = -64; self.needsDisplay = YES; }
- (void)mouseDown:(NSEvent *)e { [self clearPeakHold]; }
- (BOOL)isOpaque { return NO; }
- (void)mxPart:(NSString *)n from:(CGFloat)y height:(CGFloat)h { NSRect b = self.bounds; if (h <= 0) return;
    [[NSImage themeImageNamed:n] drawInRect:NSMakeRect(NSMidX(b) - 12.5, NSMidY(b) - 55 + y, 25, h) fromRect:NSMakeRect(0, y, 25, h) operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil]; }
- (void)drawRect:(NSRect)r { [self mxPart:@"peak-meter-dim" from:seg * 5 height:110 - seg * 5]; [self mxPart:@"peak-meter-lit" from:0 height:seg * 5]; if (hold > seg) [self mxPart:@"peak-meter-lit" from:(hold - 1) * 5 height:5]; }
@end
static void dbLabel(int i, float db, CGFloat right, CGFloat y, BOOL bg) {
    if (!i) return; // the original leaves the lowest mark unlabelled
    NSMutableDictionary *d = [@{NSFontAttributeName: NSFont.tinyThemeFont, NSForegroundColorAttributeName: MXWhite(135)} mutableCopy]; if (bg) d[NSBackgroundColorAttributeName] = MXWhite(77);
    NSString *s = [NSString stringWithFormat:@"%g dB", db];
    [s drawAtPoint:NSMakePoint(right - [s sizeWithAttributes:d].width, y - 3) withAttributes:d];
}
@interface MXMixerBackgroundView : NSView { MXThemeElement *peaks; @public int aux; } - (void)setAuxRowCount:(int)n; @end
@implementation MXMixerBackgroundView
- (void)setAuxRowCount:(int)n { aux = n; [self setNeedsDisplay:YES]; }
- (void)mxScale:(const float *)db count:(int)n rect:(NSRect)r lines:(BOOL)lines {
    for (int i = 0; i < n; i++) {
        CGFloat y = (float)(r.size.height - r.size.height * log(fabs(db[i]) + 1) / 4.1588830833596715) + r.origin.y;
        if (lines) { NSRect q = NSIntegralRect(NSMakeRect(r.origin.x, y, r.size.width, 1)); y = q.origin.y; q.size.height = 1; [MXWhite(101) set]; NSRectFill(q); q.origin.y -= 1; [MXWhite(86) set]; NSRectFill(q); }
        dbLabel(i, db[i], 846, y, lines);
    }
}
- (void)drawRect:(NSRect)x {
    CGFloat w = self.bounds.size.width - 17;
    MXGroupBackground(NSMakeRect(7, 30, w, 156), 4);
    NSRect f = NSInsetRect(NSMakeRect(7, 30, w, 152), 6, 24); f.origin.y += 5; [self mxScale:kFaderDB count:8 rect:f lines:YES];
    CGFloat y = 285; for (int i = 0; i < aux; i++, y += 43) MXGroupBackground(NSMakeRect(7, y, 806, 41), 18);
    y += 7; if (!peaks) peaks = [[MXThemeElement alloc] initWithBaseName:@"peaks-panel-background"];
    [peaks drawVariant:@"base" inRect:NSMakeRect(7, y, 928, 125) inView:self alpha:1];
    [self mxScale:kMeterDB count:7 rect:NSInsetRect(NSMakeRect(7, y - 5, 928, 125), 0, 8) lines:NO];
}
@end
@interface MXThemeElementView : NSView { MXThemeElement *e; NSString *variant; } @end
@implementation MXThemeElementView
- (instancetype)initWithCoder:(NSCoder *)d { if ((self = [super initWithCoder:d])) { variant = [d decodeObjectForKey:@"MXThemeElementVariant"]; NSString *b = [d decodeObjectForKey:@"MXThemeElementBaseName"]; if (b.length) e = [[MXThemeElement alloc] initWithBaseName:b]; } return self; }
- (void)drawRect:(NSRect)r { if (e) [e drawVariant:variant inRect:self.bounds inView:self alpha:1]; else NSFrameRect(r); }
@end

#pragma mark menus
@interface MXMenuButton : NSPopUpButton @property (nonatomic) BOOL selectionIsInvalid; @property (nonatomic, strong) NSImage *mxImage; @end
@interface MXPopUpButtonCell : NSPopUpButtonCell @end
@implementation MXPopUpButtonCell
- (void)drawWithFrame:(NSRect)f inView:(NSView *)v {
    MXMenuButton *b = (id)v; static MXThemeElement *e; if (!e) e = [[MXThemeElement alloc] initWithBaseName:@"popup-control"];
    if (b.mxImage) { // "!" replaces the arrow while the chosen source is switched off
        MXComposite(b.selectionIsInvalid ? [NSImage themeImageNamed:@"input-popup-background.png"] ?: b.mxImage : b.mxImage, f.origin, 1);
        if (b.selectionIsInvalid) [@"!" drawAtPoint:NSMakePoint(NSMidX(f) - 2, f.origin.y + 2) withAttributes:@{NSForegroundColorAttributeName: NSColor.whiteColor, NSFontAttributeName: [NSFont menuFontOfSize:16]}];
        return; }
    [e drawVariant:@"base" inRect:f inView:v alpha:self.isEnabled ? 1 : .33];
    if (self.numberOfItems <= 0) return;
    NSAttributedString *t = [self.selectedItem.title ?: @"" themeMenuTextAttributedStringWithStyle:b.selectionIsInvalid ? 12 : self.isEnabled ? 0 : MXStyleDisabled]; NSSize z = t.size;
    [t drawAtPoint:NSMakePoint(NSMidX(f) - z.width / 2, NSMidY(f) - z.height / 2)];
}
@end
@implementation MXMenuButton
FLIP(NO)
- (void)setSelectionIsInvalid:(BOOL)b { if (_selectionIsInvalid != b) { _selectionIsInvalid = b; self.needsDisplay = YES; } }
- (void)setMxImage:(NSImage *)i { _mxImage = i; if (i) { NSRect f = self.frame; f.size = i.size; self.frame = f; } [self setNeedsDisplay:YES]; }
- (void)awakeFromNib {
    [super awakeFromNib]; NSPopUpButtonCell *o = self.cell; if ([o isKindOfClass:MXPopUpButtonCell.class]) return;
    MXPopUpButtonCell *n = [[MXPopUpButtonCell alloc] initTextCell:o.stringValue ?: @"" pullsDown:NO]; n.autoenablesItems = o.autoenablesItems; n.altersStateOfSelectedItem = YES; n.usesItemFromMenu = NO;
    if (![self infoForBinding:@"content"]) n.menu = o.menu; n.target = o.target; n.action = o.action; n.enabled = o.isEnabled;
    self.cell = n; NSRect f = self.frame; f.size.height = 23; self.frame = f;
}
- (void)drawRect:(NSRect)r { [self.cell drawWithFrame:self.bounds inView:self]; }
@end

#pragma mark tabs
@interface MXTabView : NSTabView { MXThemeElement *e; } @end
@implementation MXTabView
FLIP(YES)
- (void)drawRect:(NSRect)x {
    NSRect c = self.bounds; c.origin.y += 33; c.size.height -= 33;
    int grey[3] = {0, 86, 67}; for (int i = 0; i < 3; i++) { [(i ? MXWhite(grey[i]) : NSColor.blackColor) set]; [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(c, i, i) xRadius:4 yRadius:4] fill]; }
    if (!e) { e = [[MXThemeElement alloc] initWithBaseName:@"tab"]; [e setVariant:@"leftmost-selected" inheritsFromVariant:@"selected"]; [e setVariant:@"leftmost" inheritsFromVariant:@"base"]; }
    CGFloat left = 0; int i = 0;
    for (NSTabViewItem *t in self.tabViewItems) {
        BOOL sel = t == self.selectedTabViewItem; CGFloat lw = [t.label themeTabLabelAttributedStringWithStyle:3].size.width; NSRect r = NSMakeRect(left, 2, lw + 24, 33);
        if (i == 0) { [e drawVariant:@"leftmost" inRect:r inView:self alpha:1]; if (sel) { NSRect q = r; q.size.width -= 1; [e drawVariant:@"leftmost-selected" inRect:q inView:self alpha:1]; } }
        else { [e drawVariant:@"base" inRect:r inView:self alpha:1]; if (sel) [e drawVariant:@"selected" inRect:NSInsetRect(r, 1, 0) inView:self alpha:1]; }
        NSAttributedString *s = [t.label themeTabLabelAttributedStringWithStyle:sel ? MXStyleSelected : 0];
        [s drawAtPoint:NSMakePoint(NSMidX(r) - s.size.width / 2, 8)]; left += lw + 25; i++;
    }
}
- (NSTabViewItem *)tabViewItemAtPoint:(NSPoint)p {
    CGFloat left = 0; if (p.y < 2 || p.y > 33) return nil;
    for (NSTabViewItem *t in self.tabViewItems) { CGFloat w = [t.label themeTabLabelAttributedStringWithStyle:3].size.width + 24; if (p.x >= left && p.x < left + w) return t; left += w + 1; } return nil;
}
- (void)mouseDown:(NSEvent *)ev { NSTabViewItem *t = [self tabViewItemAtPoint:[self convertPoint:ev.locationInWindow fromView:nil]]; if (t && t != self.selectedTabViewItem) { [self selectTabViewItem:t]; self.needsDisplay = YES; } }
@end
