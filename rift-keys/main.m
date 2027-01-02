// Keybind cheat sheet: one dark panel in the middle of the screen, like niri's hotkey overlay.
// Usage: rift-keys <file>. The file has groups separated by blank lines: a title line, then
// "keys<TAB>what it does" lines. Any key or click closes it.
#import <Cocoa/Cocoa.h>

@interface Panel : NSPanel
@end
@implementation Panel
// Borderless windows refuse keyboard focus by default, and then no key would close it.
- (BOOL)canBecomeKeyWindow { return YES; }
@end

static NSColor *rgb(int hex) {
  return [NSColor colorWithSRGBRed:((hex >> 16) & 255) / 255.0
                             green:((hex >> 8) & 255) / 255.0
                              blue:(hex & 255) / 255.0
                             alpha:1];
}

static NSTextField *group(NSString *block) {
  NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
  style.tabStops = @[ [[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:150 options:@{}] ];
  style.lineSpacing = 6;
  NSFont *font = [NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular];
  NSFont *bold = [NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightBold];
  NSMutableAttributedString *text = [NSMutableAttributedString new];
  void (^add)(NSString *, NSFont *, int) = ^(NSString *s, NSFont *f, int hex) {
    [text appendAttributedString:[[NSAttributedString alloc]
                                     initWithString:s
                                         attributes:@{
                                           NSFontAttributeName : f,
                                           NSForegroundColorAttributeName : rgb(hex),
                                           NSParagraphStyleAttributeName : style
                                         }]];
  };
  NSArray<NSString *> *lines = [block componentsSeparatedByString:@"\n"];
  add(lines[0], bold, 0xcba6f7);
  for (NSUInteger i = 1; i < lines.count; i++) {
    NSArray<NSString *> *parts = [lines[i] componentsSeparatedByString:@"\t"];
    add([@"\n" stringByAppendingString:parts[0]], font, 0xe6e1cf);
    if (parts.count > 1) add([@"\t" stringByAppendingString:parts[1]], font, 0x8a919c);
  }
  return [NSTextField labelWithAttributedString:text];
}

static NSStackView *stack(NSArray<NSView *> *views, NSUserInterfaceLayoutOrientation orientation, CGFloat spacing) {
  NSStackView *s = [NSStackView stackViewWithViews:views];
  s.orientation = orientation;
  s.alignment = orientation == NSUserInterfaceLayoutOrientationVertical ? NSLayoutAttributeLeading : NSLayoutAttributeTop;
  s.spacing = spacing;
  return s;
}

int main(int argc, char **argv) {
  @autoreleasepool {
    NSString *text = argc > 1 ? [NSString stringWithContentsOfFile:@(argv[1]) encoding:NSUTF8StringEncoding error:nil] : nil;
    if (!text) {
      fprintf(stderr, "usage: rift-keys <file>\n");
      return 1;
    }
    NSApplication *app = NSApplication.sharedApplication;
    app.activationPolicy = NSApplicationActivationPolicyAccessory;

    // Groups fill two columns, each new one going to the shorter column.
    NSMutableArray<NSView *> *columns[2] = {[NSMutableArray new], [NSMutableArray new]};
    NSUInteger lines[2] = {0, 0};
    text = [text stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet];
    for (NSString *block in [text componentsSeparatedByString:@"\n\n"]) {
      int c = lines[1] < lines[0];
      [columns[c] addObject:group(block)];
      lines[c] += [block componentsSeparatedByString:@"\n"].count + 1;
    }
    NSStackView *content = stack(@[
      stack(columns[0], NSUserInterfaceLayoutOrientationVertical, 22),
      stack(columns[1], NSUserInterfaceLayoutOrientationVertical, 22)
    ], NSUserInterfaceLayoutOrientationHorizontal, 48);
    content.edgeInsets = NSEdgeInsetsMake(28, 32, 28, 32);
    content.wantsLayer = YES;
    content.layer.backgroundColor = [rgb(0x0b0e14) colorWithAlphaComponent:0.95].CGColor;
    content.layer.borderColor = rgb(0xcba6f7).CGColor;
    content.layer.borderWidth = 2;
    content.layer.cornerRadius = 10;

    NSSize size = content.fittingSize;
    NSPoint mouse = NSEvent.mouseLocation;
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *s in NSScreen.screens)
      if (NSPointInRect(mouse, s.frame)) screen = s;
    NSRect frame = NSMakeRect(NSMidX(screen.frame) - size.width / 2, NSMidY(screen.frame) - size.height / 2, size.width, size.height);
    // Non-activating: the app underneath stays active, so focus is unchanged when this closes.
    Panel *panel = [[Panel alloc] initWithContentRect:frame
                                            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                              backing:NSBackingStoreBuffered
                                                defer:NO];
    panel.title = @"Rift keybinds";
    panel.opaque = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.level = NSPopUpMenuWindowLevel;
    panel.hidesOnDeactivate = NO;
    panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary;
    panel.contentView = content;
    [panel makeKeyAndOrderFront:nil];

    NSEventMask mask = NSEventMaskKeyDown | NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown;
    [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *e) { exit(0); }];
    [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown
                                           handler:^(NSEvent *e) { exit(0); }];
    [app run];
  }
  return 0;
}
