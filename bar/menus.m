// Opens macOS's own menu bar pop-ups (Wi-Fi, battery, ...) for the icons in the top bar.
//
//   top-bar            stays in the background, since macOS gives Accessibility permission to an app
//   top-bar wifi       asks it to open that pop-up; of several names, the first one that's in the menu bar
//   top-bar list       logs the names in the menu bar
//
// KEY=VALUE arguments tune how it opens, so that trying something else doesn't change the app: macOS asks for
// the permission again when it does.
//   reveal=1   count the hidden menu bar as shown meanwhile     alpha=0    but draw it this opaque
//   before=60  milliseconds to wait for that                    after=250  and before hiding it again
//   method=press  or click, which moves the pointer there and back
#import <Cocoa/Cocoa.h>
#include <dlfcn.h>

static NSString *const Request = @"local.top-bar.request";
static NSString *const Prefix = @"com.apple.menuextra.";

static id attribute(id element, CFStringRef name) {
  CFTypeRef value = NULL;
  AXUIElementCopyAttributeValue((__bridge AXUIElementRef)element, name, &value);
  return CFBridgingRelease(value);
}

static CGRect frameOf(id item) {
  CGRect frame = CGRectZero;
  id origin = attribute(item, kAXPositionAttribute), size = attribute(item, kAXSizeAttribute);
  if (origin) AXValueGetValue((__bridge AXValueRef)origin, kAXValueTypeCGPoint, &frame.origin);
  if (size) AXValueGetValue((__bridge AXValueRef)size, kAXValueTypeCGSize, &frame.size);
  return frame;
}

// The pop-ups' menu bar items by name: wifi, battery, clock, controlcenter, ...
static NSDictionary<NSString *, id> *menuBarItems(void) {
  NSMutableDictionary *items = [NSMutableDictionary new];
  for (NSRunningApplication *app in
       [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.controlcenter"]) {
    id element = CFBridgingRelease(AXUIElementCreateApplication(app.processIdentifier));
    AXUIElementSetMessagingTimeout((__bridge AXUIElementRef)element, 2);
    id bar = attribute(element, kAXExtrasMenuBarAttribute);
    for (id item in bar ? attribute(bar, kAXChildrenAttribute) : @[]) {
      NSString *name = attribute(item, kAXIdentifierAttribute);
      if ([name hasPrefix:Prefix]) items[[name substringFromIndex:Prefix.length]] = item;
    }
  }
  return items;
}

static void showMenuBar(BOOL show, float alpha) {
  static int (*connection)(void);
  static void (*setVisible)(int, int, bool), (*setAlpha)(int, double, double, float);
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    void *skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
    if (!skylight) return;
    connection = dlsym(skylight, "SLSMainConnectionID");
    setVisible = dlsym(skylight, "SLSSetMenuBarVisibilityOverrideOnDisplay");
    setAlpha = dlsym(skylight, "SLSSetMenuBarInsetAndAlpha");
  });
  if (!connection || !setVisible || !setAlpha) return;
  if (show) setAlpha(connection(), 0, 1, alpha);
  setVisible(connection(), 0, show);
  setAlpha(connection(), 0, 1, show ? alpha : 1);
}

static void click(CGPoint point) {
  CGEventRef now = CGEventCreate(NULL);
  CGPoint back = CGEventGetLocation(now);
  CFRelease(now);
  for (int type = kCGEventLeftMouseDown; type <= kCGEventLeftMouseUp; type++) {
    CGEventRef event = CGEventCreateMouseEvent(NULL, type, point, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, event);
    CFRelease(event);
    usleep(20000);
  }
  CGWarpMouseCursorPosition(back);
}

static void handle(NSString *request) {
  NSMutableDictionary *options = [@{@"reveal" : @"1", @"alpha" : @"0", @"before" : @"60", @"after" : @"250",
                                    @"method" : @"press"} mutableCopy];
  NSMutableArray *names = [NSMutableArray new];
  for (NSString *word in [request componentsSeparatedByString:@" "]) {
    NSRange equals = [word rangeOfString:@"="];
    if (equals.location == NSNotFound) [names addObject:word];
    else options[[word substringToIndex:equals.location]] = [word substringFromIndex:NSMaxRange(equals)];
  }
  if (!AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge id)kAXTrustedCheckOptionPrompt : @YES})) {
    NSLog(@"%@: not allowed yet", request);
    return;
  }
  NSDictionary *items = menuBarItems();
  if ([names isEqual:@[ @"list" ]]) {
    for (NSString *name in items) NSLog(@"%@ %@", name, NSStringFromRect(frameOf(items[name])));
    return;
  }
  for (NSString *name in names) {
    id item = items[name];
    if (!item) continue;
    BOOL reveal = [options[@"reveal"] boolValue];
    if (reveal) showMenuBar(YES, [options[@"alpha"] floatValue]);
    usleep([options[@"before"] intValue] * 1000);
    CGRect frame = frameOf(item);
    AXError error = kAXErrorSuccess;
    if ([options[@"method"] isEqual:@"click"]) click(CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame)));
    else error = AXUIElementPerformAction((__bridge AXUIElementRef)item, kAXPressAction);
    usleep([options[@"after"] intValue] * 1000);
    if (reveal) showMenuBar(NO, 1);
    NSLog(@"%@: opened %@ at %@ (%d)", request, name, NSStringFromRect(frame), error);
    return;
  }
  NSLog(@"%@: not in the menu bar", request);
}

int main(int argc, char **argv) {
  @autoreleasepool {
    NSDistributedNotificationCenter *center = NSDistributedNotificationCenter.defaultCenter;
    if (argc > 1) {
      NSArray *words = NSProcessInfo.processInfo.arguments;
      NSString *request = [[words subarrayWithRange:NSMakeRange(1, words.count - 1)] componentsJoinedByString:@" "];
      [center postNotificationName:Request object:request userInfo:nil deliverImmediately:YES];
      return 0;
    }
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    [center addObserverForName:Request object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *note) { handle(note.object); }];
    if (AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge id)kAXTrustedCheckOptionPrompt : @YES})) {
      NSLog(@"ready");
    } else {
      NSLog(@"waiting for Accessibility permission");
      [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *timer) {
        if (!AXIsProcessTrusted()) return;
        NSLog(@"ready");
        [timer invalidate];
      }];
    }
    [NSApp run];
  }
}
