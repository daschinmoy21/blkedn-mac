// What his menu is made of: pixel letters, plates with stepped corners, and the buttons on them. main.m puts it together.
#import <Cocoa/Cocoa.h>

#import "pet.h"

static const double Dot = 2; // the size of a pixel in the menu
enum { Ink = 0x140c08, Paper = 0xf6f0e6, Card = 0xfffaf0, Shade = 0xdccbb2, Dim = 0x80654f, Sun = 0xffd166, Ember = 0xff5a3c };

static NSString *const Paw = @"..##.##..\n"
                             @"..##.##..\n"
                             @"##.....##\n"
                             @"##.###.##\n"
                             @"..#####..\n"
                             @".#######.\n"
                             @".#######.\n"
                             @"..##.##..";
static NSString *const Frisbee = @"...#####...\n"
                                 @".##wwwff##.\n"
                                 @"#fffffffff#\n"
                                 @".##fffff##.\n"
                                 @"...#####...";
static NSString *const Moon = @"..####...\n"
                              @".#yy#....\n"
                              @"#yy#.....\n"
                              @"#yy#.....\n"
                              @"#yyy#..##\n"
                              @"#yyyy##y#\n"
                              @".#yyyyy#.\n"
                              @"..#####..";
static NSString *const Eye = @"..#####..\n"
                             @".#wwwww#.\n"
                             @"#ww###ww#\n"
                             @"#ww###ww#\n"
                             @".#wwwww#.\n"
                             @"..#####..";

static NSColor *color(uint32_t code) { return [NSColor colorWithSRGBRed:(code >> 16) / 255.0 green:(code >> 8 & 255) / 255.0 blue:(code & 255) / 255.0 alpha:1]; }

static NSString *glyph(NSString *character) {
  static NSMutableDictionary *all;
  if (!all) {
    all = [letters() mutableCopy];
    [all addEntriesFromDictionary:@{
      @"Q" : @"###. #.#. #.#. #.#. ####", // the other one looks like a small one here
      @"0" : @"### #.# #.# #.# ###",
      @"1" : @".#. ##. .#. .#. ###",
      @"2" : @"### ..# ### #.. ###",
      @"3" : @"### ..# .## ..# ###",
      @"4" : @"#.# #.# ### ..# ..#",
      @"5" : @"### #.. ### ..# ###",
      @"6" : @"### #.. ### #.# ###",
      @"7" : @"### ..# ..# .#. .#.",
      @"8" : @"### #.# ### #.# ###",
      @"9" : @"### #.# ### ..# ###",
      @"." : @". . . . #",
      @"," : @".. .. .. .# #.",
      @"'" : @"# # . . .",
      @"-" : @"... ... ### ... ...",
      @"…" : @"..... ..... ..... ..... #.#.#",
    }];
  }
  return all[character];
}

// Writes a line from its top left corner, in a view that's upside down, and returns how wide it is. Without a color it only
// measures. A name in letters that aren't drawn here gets the Mac's own.
static double spell(NSString *text, NSPoint at, double dot, NSColor *ink) {
  NSMutableArray<NSArray<NSString *> *> *drawn = [NSMutableArray new];
  NSString *upper = text.uppercaseString;
  for (NSUInteger i = 0; i < upper.length; i++) {
    NSString *each = glyph([upper substringWithRange:NSMakeRange(i, 1)]);
    if (!each) {
      NSDictionary *look = @{NSFontAttributeName : [NSFont monospacedSystemFontOfSize:dot * 6 weight:NSFontWeightBold], NSForegroundColorAttributeName : ink ?: NSColor.clearColor};
      NSSize size = [text sizeWithAttributes:look];
      if (ink) [text drawAtPoint:NSMakePoint(at.x, at.y + dot * 2.5 - size.height / 2) withAttributes:look];
      return ceil(size.width);
    }
    [drawn addObject:[each componentsSeparatedByString:@" "]];
  }
  [ink set];
  double x = 0;
  for (NSArray<NSString *> *rows in drawn) {
    for (int r = 0; r < 5 && ink; r++)
      for (NSUInteger c = 0; c < rows[r].length; c++)
        if ([rows[r] characterAtIndex:c] == '#') NSRectFill(NSMakeRect(at.x + x + c * dot, at.y + r * dot, dot, dot));
    x += (rows[0].length + 1) * dot;
  }
  return MAX(0, x - dot);
}

// As much of it as fits.
static NSString *fit(NSString *text, double width, double dot) {
  if (spell(text, NSZeroPoint, dot, nil) <= width) return text;
  while (text.length && spell([text stringByAppendingString:@"…"], NSZeroPoint, dot, nil) > width)
    text = [text substringToIndex:[text rangeOfComposedCharacterSequenceAtIndex:text.length - 1].location];
  return [text stringByAppendingString:@"…"];
}

// A box without its corners, or with two steps there.
static void plate(NSRect box, uint32_t fill, int steps) {
  [color(fill) set];
  for (int i = 0; i <= steps; i++) NSRectFill(NSInsetRect(box, i * Dot, (steps - i) * Dot));
}

// A picture with sharp pixels, in a view that's upside down.
static void stamp(CGImageRef picture, NSRect box) {
  CGContextRef context = NSGraphicsContext.currentContext.CGContext;
  CGContextSaveGState(context);
  CGContextSetInterpolationQuality(context, kCGInterpolationNone);
  CGContextTranslateCTM(context, NSMinX(box), NSMaxY(box));
  CGContextScaleCTM(context, 1, -1);
  CGContextDrawImage(context, CGRectMake(0, 0, NSWidth(box), NSHeight(box)), picture);
  CGContextRestoreGState(context);
}

// A line of text.
@interface Words : NSView
@end
@implementation Words {
  NSString *text;
  double dot;
  uint32_t ink;
}
+ (Words *)say:(NSString *)text at:(NSPoint)at width:(double)width dot:(double)dot ink:(uint32_t)ink {
  Words *words = [[Words alloc] initWithFrame:NSMakeRect(at.x, at.y, width, dot * 5)];
  words->text = text, words->dot = dot, words->ink = ink;
  words.accessibilityElement = YES;
  words.accessibilityRole = NSAccessibilityStaticTextRole;
  words.accessibilityValue = text;
  return words;
}
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty { spell(fit(text, NSWidth(self.bounds), dot), NSZeroPoint, dot, color(ink)); }
@end

// Keys to press, or what to do with the mouse, and what it does.
@interface Hint : NSView
@end
@implementation Hint {
  NSArray<NSString *> *keys;
  NSString *does;
}
+ (Hint *)keys:(NSArray<NSString *> *)keys does:(NSString *)does in:(NSRect)box {
  Hint *hint = [[Hint alloc] initWithFrame:box];
  hint->keys = keys, hint->does = does;
  hint.accessibilityElement = YES;
  hint.accessibilityRole = NSAccessibilityStaticTextRole;
  hint.accessibilityValue = say(@"%@: %@", [keys componentsJoinedByString:@" "], does);
  return hint;
}
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
  double left = 0;
  for (NSString *key in keys) {
    double wide = spell(key, NSZeroPoint, Dot, nil) + 12;
    NSRect cap = NSMakeRect(left, 0, wide, 20);
    plate(cap, Ink, 1);
    plate(NSInsetRect(cap, Dot, Dot), Shade, 0);
    plate(NSMakeRect(left + Dot, Dot, wide - 2 * Dot, 14), Card, 0);
    spell(key, NSMakePoint(left + 6, 4), Dot, color(Ink));
    left += wide + 4;
  }
  spell(does, NSMakePoint(NSWidth(self.bounds) - spell(does, NSZeroPoint, Dot, nil), 4), Dot, color(Dim));
}
@end

// A button. It may have a picture, be one of a few to choose from, or be a switch with a line that explains it.
@interface Key : NSButton
@property NSString *art, *about, *what;
@property Pet *face;
@property BOOL switches;
@end
@implementation Key
+ (Key *)key:(NSString *)title in:(NSRect)box for:(id)target does:(SEL)action {
  Key *key = [[Key alloc] initWithFrame:box];
  key.title = title, key.target = target, key.action = action;
  key.bordered = NO;
  [key addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                    options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect
                                                      owner:key userInfo:nil]];
  return key;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)mouseEntered:(NSEvent *)event { self.needsDisplay = YES; }
- (void)mouseExited:(NSEvent *)event { self.needsDisplay = YES; }
- (void)drawRect:(NSRect)dirty {
  NSRect all = self.bounds;
  bool on = self.state == NSControlStateValueOn, down = self.highlighted && self.enabled;
  bool over = self.enabled && NSPointInRect([self convertPoint:self.window.mouseLocationOutsideOfEventStream fromView:nil], all);
  bool chosen = self.window.firstResponder == self; // with the keyboard
  uint32_t ink = self.enabled ? Ink : 0xab9a86;
  double middle = NSMidY(all);
  if (self.switches) {
    spell(self.title, NSMakePoint(0, self.about ? middle - 13 : middle - 5), Dot, color(ink));
    if (self.about) spell(self.about, NSMakePoint(0, middle + 3), Dot, color(Dim));
    NSRect slot = NSMakeRect(NSWidth(all) - 40, middle - 10, 40, 20);
    plate(slot, chosen ? Ember : Ink, 1);
    plate(NSInsetRect(slot, Dot, Dot), on ? Sun : Shade, 1);
    NSRect knob = NSMakeRect(NSMinX(slot) + (on ? 20 : 0), NSMinY(slot), 20, 20);
    plate(knob, chosen ? Ember : Ink, 1);
    plate(NSInsetRect(knob, Dot, Dot), over ? 0xffffff : Card, 1);
    return;
  }
  // It stands out a little, until it's pressed.
  NSRect top = NSMakeRect(0, down || on ? Dot : 0, NSWidth(all), NSHeight(all) - Dot);
  plate(all, chosen ? Ember : self.enabled ? Ink : Shade, 1);
  plate(NSInsetRect(all, Dot, Dot), on ? 0xe9a94a : Shade, 0);
  NSRect face = NSMakeRect(Dot, NSMinY(top) + Dot, NSWidth(all) - 2 * Dot, NSHeight(top) - 3 * Dot);
  plate(face, on ? Sun : !self.enabled ? Paper : over ? 0xffeec2 : Card, 0);
  middle = NSMidY(face);
  if (self.face) {
    CGImageRef small = picture(self.face, Sitting1, false);
    stamp(small, NSMakeRect(round(NSMidX(all) - Columns), NSMinY(face) + 4, Columns * 2, Rows * 2));
    CGImageRelease(small);
    NSString *name = fit(self.title, NSWidth(all) - 12, Dot);
    spell(name, NSMakePoint(round((NSWidth(all) - spell(name, NSZeroPoint, Dot, nil)) / 2), NSMaxY(face) - 15), Dot, color(ink));
    return;
  }
  double left = 10;
  if (self.art) {
    CGImageRef small = image(self.art, props());
    double wide = CGImageGetWidth(small) * Dot, high = CGImageGetHeight(small) * Dot;
    CGContextSetAlpha(NSGraphicsContext.currentContext.CGContext, self.enabled ? 1 : 0.35);
    stamp(small, NSMakeRect(left, round(middle - high / 2), wide, high));
    CGContextSetAlpha(NSGraphicsContext.currentContext.CGContext, 1);
    CGImageRelease(small);
    left += wide + 8;
  }
  NSString *title = fit(self.title, NSWidth(all) - left - 6, Dot);
  if (!self.art) left = round((NSWidth(all) - spell(title, NSZeroPoint, Dot, nil)) / 2);
  spell(title, NSMakePoint(left, round(middle - 5)), Dot, color(ink));
}
@end

// The pet up close, like on the app's icon.
@interface Portrait : NSView
@property id picture;
@property NSPoint from; // the left column and top row
@property BOOL snores;
@end
@implementation Portrait
static const int Across = 14; // pixels of the pet
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
  plate(self.bounds, Ink, 2);
  NSRect inside = NSInsetRect(self.bounds, 2 * Dot, 2 * Dot);
  double size = NSWidth(inside) / Across;
  for (int i = 0; i < Across; i++) {
    double part = i / (Across - 1.0);
    [[NSColor colorWithSRGBRed:(252 - 2 * part) / 255 green:(207 - 63 * part) / 255 blue:(106 - 21 * part) / 255 alpha:1] set];
    NSRectFill(NSMakeRect(NSMinX(inside), NSMinY(inside) + i * size, NSWidth(inside), size));
  }
  [NSGraphicsContext saveGraphicsState];
  NSRectClip(inside);
  stamp((__bridge CGImageRef)self.picture, NSMakeRect(NSMinX(inside) - self.from.x * size, NSMinY(inside) - self.from.y * size, Columns * size, Rows * size));
  if (self.snores) {
    CGImageRef letter = image(Snore, props());
    stamp(letter, NSMakeRect(NSMinX(inside) + 8, NSMinY(inside) + 22, 14, 14));
    stamp(letter, NSMakeRect(NSMinX(inside) + 22, NSMinY(inside) + 6, 14, 14));
    CGImageRelease(letter);
  }
  [NSGraphicsContext restoreGraphicsState];
}
@end

// What the menu is on. The menu goes away with Escape.
@interface Board : NSView
@property BOOL bare; // without its frame
@end
@implementation Board
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)drawRect:(NSRect)dirty {
  if (self.bare) return;
  plate(self.bounds, Ink, 3);
  plate(NSInsetRect(self.bounds, 2 * Dot, 2 * Dot), Paper, 2);
}
@end

@interface Sheet : NSPanel
@end
@implementation Sheet
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)cancelOperation:(id)sender { [self orderOut:nil]; }
@end
