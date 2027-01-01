// Opens or closes Ghostty's drop-down terminal, by pressing View > Quick Terminal in its menu.
// Ghostty can bind a key for this itself, but then it needs Accessibility, and so would get everything that runs in
// the terminal. Rift already has it, and lends it to what it starts.
#import <Cocoa/Cocoa.h>

static id get(id element, CFStringRef attribute) {
  CFTypeRef value = NULL;
  AXUIElementCopyAttributeValue((__bridge AXUIElementRef)element, attribute, &value);
  return CFBridgingRelease(value);
}

int main(void) {
  @autoreleasepool {
    NSRunningApplication *ghostty = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.mitchellh.ghostty"].firstObject;
    if (!ghostty) return execl("/usr/bin/open", "open", "-a", "Ghostty", NULL);
    if (!AXIsProcessTrusted()) {
      fputs("rift-drop: no Accessibility permission; it only works when Rift starts it\n", stderr);
      return 1;
    }
    id app = CFBridgingRelease(AXUIElementCreateApplication(ghostty.processIdentifier));
    for (id menu in get(get(app, kAXMenuBarAttribute), kAXChildrenAttribute))
      for (id item in get([get(menu, kAXChildrenAttribute) firstObject], kAXChildrenAttribute))
        if ([get(item, kAXTitleAttribute) isEqual:@"Quick Terminal"])
          return AXUIElementPerformAction((__bridge AXUIElementRef)item, kAXPressAction) != kAXErrorSuccess;
    fputs("rift-drop: Ghostty has no Quick Terminal menu item\n", stderr);
    return 1;
  }
}
