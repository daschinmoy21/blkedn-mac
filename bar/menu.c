// menu NAME...: opens one of macOS's own menu bar pop-ups through TopBar.app (menus.m), without the hidden
// menu bar flashing up. The pop-up only opens properly while the menu bar is out, so this brings it out fully
// transparent, and makes it opaque again only once it's back out of sight. TopBar could do that itself (reveal=1),
// but changing TopBar means allowing it under Accessibility again; this part needs no permission.
#include <ApplicationServices/ApplicationServices.h>
#include <dlfcn.h>
#include <stdbool.h>
#include <unistd.h>

// Whether the menu bar is all the way out (1), moving (0) or hidden (-1).
static int menuBar(void) {
  int state = -1;
  CFArrayRef windows = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
  for (CFIndex i = 0; windows && i < CFArrayGetCount(windows); i++) {
    CFDictionaryRef window = CFArrayGetValueAtIndex(windows, i);
    int layer = 0;
    CGRect frame = CGRectZero;
    CFNumberGetValue(CFDictionaryGetValue(window, kCGWindowLayer), kCFNumberIntType, &layer);
    CGRectMakeWithDictionaryRepresentation(CFDictionaryGetValue(window, kCGWindowBounds), &frame);
    if (layer == kCGMainMenuWindowLevel && frame.size.width > 1000) state = frame.origin.y >= 0;
  }
  if (windows) CFRelease(windows);
  return state;
}

static void waitFor(int state, int milliseconds) {
  for (; milliseconds > 0 && menuBar() != state; milliseconds -= 15) usleep(15000);
}

int main(int argc, char **argv) {
  void *skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
  int (*connection)(void) = skylight ? dlsym(skylight, "SLSMainConnectionID") : NULL;
  void (*setVisible)(int, int, bool) = skylight ? dlsym(skylight, "SLSSetMenuBarVisibilityOverrideOnDisplay") : NULL;
  void (*setAlpha)(int, double, double, float) = skylight ? dlsym(skylight, "SLSSetMenuBarInsetAndAlpha") : NULL;
  bool can = connection && setVisible && setAlpha;
  int me = can ? connection() : 0;

  CFMutableStringRef request = CFStringCreateMutableCopy(NULL, 0, CFSTR("reveal=0 before=0 after=0"));
  for (int i = 1; i < argc; i++) CFStringAppendFormat(request, NULL, CFSTR(" %s"), argv[i]);

  if (can) {
    setAlpha(me, 0, 1, 0);
    setVisible(me, 0, true);
    setAlpha(me, 0, 1, 0);
    waitFor(1, 600);
    usleep(120000); // its items settle
  }
  CFNotificationCenterPostNotificationWithOptions(CFNotificationCenterGetDistributedCenter(),
                                                  CFSTR("local.top-bar.request"), request, NULL,
                                                  kCFNotificationDeliverImmediately);
  CFRelease(request);
  if (can) {
    usleep(250000); // the pop-up opens
    setVisible(me, 0, false);
    setAlpha(me, 0, 1, 0);
    waitFor(-1, 1500);
    usleep(100000);
    setAlpha(me, 0, 1, 1);
  }
  return 0;
}
