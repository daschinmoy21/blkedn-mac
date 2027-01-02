// rift-swipe FINGERS: swiping up or down with that many fingers goes to the next or previous Rift workspace.
// Rift itself only does this sideways. It reads the trackpad directly, which needs no permission; macOS's own
// swipe with as many fingers has to be off, or both happen.
#import <Cocoa/Cocoa.h>
#include <dlfcn.h>
#include <spawn.h>

// One finger, as MultitouchSupport reports it. x and y go from 0 to 1, from the bottom left.
typedef struct {
  int frame;
  double time;
  int id, state, unknown[2];
  float x, y, velocity[2], rest[12];
} Finger;
_Static_assert(sizeof(Finger) == 96, "MultitouchSupport's layout");

static int fingers;

// Feed it every frame: 1 for a swipe up, -1 for down, otherwise 0. Once per swipe, until the fingers lift.
static int swipe(const Finger *finger, int count) {
  static enum { Idle, Tracking, Done } phase;
  static float startX, startY;
  float x = 0, y = 0;
  int down = 0;
  for (int i = 0; i < count; i++)
    if (finger[i].state >= 3 && finger[i].state <= 5) x += finger[i].x, y += finger[i].y, down++; // not hovering
  if (down > fingers) phase = Done; // another gesture
  else if (down < fingers && phase == Tracking) phase = Done;
  if (down == 0) phase = Idle;
  if (down != fingers || phase == Done) return 0;
  x /= down, y /= down;
  if (phase == Idle) {
    phase = Tracking, startX = x, startY = y;
    return 0;
  }
  float dx = fabsf(x - startX), dy = y - startY;
  if (dx > 0.12 && dx > fabsf(dy)) phase = Done; // sideways
  if (fabsf(dy) < 0.12 || dx > fabsf(dy) / 2) return 0;
  phase = Done;
  return dy > 0 ? 1 : -1;
}

static int onFrame(void *device, const Finger *finger, int count, double time, int frame) {
  int direction = swipe(finger, count);
  if (direction) {
    // Up goes to the next one, as if pushing the current workspace up. Like niri. (false: don't skip empty ones)
    char *const command[] = {"rift-cli", "execute", "workspace", direction > 0 ? "next" : "prev", "false", NULL};
    posix_spawn(NULL, "/opt/homebrew/bin/rift-cli", NULL, NULL, command, NULL);
  }
  return 0;
}

int main(int argc, char **argv) {
  @autoreleasepool {
    fingers = argc > 1 ? atoi(argv[1]) : 4;
    signal(SIGCHLD, SIG_IGN);
    void *support = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
    CFArrayRef (*list)(void) = support ? dlsym(support, "MTDeviceCreateList") : NULL;
    void (*listen)(const void *, void *) = support ? dlsym(support, "MTRegisterContactFrameCallback") : NULL;
    int (*start)(const void *, int) = support ? dlsym(support, "MTDeviceStart") : NULL;
    if (!list || !listen || !start) {
      NSLog(@"this macOS version no longer lets programs read the trackpad");
      return 0;
    }
    NSArray *devices = CFBridgingRelease(list());
    for (id device in devices) listen((__bridge void *)device, onFrame), start((__bridge void *)device, 0);

    // After sleep, or when a trackpad comes or goes, launchd starts it afresh.
    [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidWakeNotification object:nil queue:nil
                                                            usingBlock:^(NSNotification *note) { exit(1); }];
    [NSTimer scheduledTimerWithTimeInterval:10 repeats:YES block:^(NSTimer *timer) {
      if ([CFBridgingRelease(list()) count] != devices.count) exit(1);
    }];
    [NSRunLoop.mainRunLoop run];
  }
}
