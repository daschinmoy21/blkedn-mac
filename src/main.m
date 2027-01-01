// Bonnie, a very fun dog, drops by at the bottom of the screen every now and then. He peeks in from the edge, strolls
// and sniffs around, comes to see what you're doing, or asks you to play and dashes about. Or he chases a frisbee and
// catches it. Then he's off again, or he goes to sleep in the bottom right corner. If he's in the way there, drag him
// somewhere else and he sleeps on; from then on that's his spot. A click wakes him up.
// Click to pet him, and keep petting to make him spin. Drag to carry him; from high up he comes down by parachute.
// Only he takes clicks, not the gaps around him. When you're away he sleeps.
//
// Opening the app again calls him. So does `Bonnie call`; there's also throw, bed, hide and menu, for keyboard
// shortcuts. They reach the Bonnie that's already running.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

#import "art.h"

static const int Columns = 26, Rows = 19, Scale = 3;
static const double Width = Columns * Scale, Height = Rows * Scale;
static const double Side = 15, Above = 42;                   // room for the frisbee in his mouth, and for the parachute
static const NSSize Disc = {13 * Scale, 5 * Scale};
static const double Stroll = 75, Trot = 210, Run = 640;      // points a second
static const double Jump = 78, Leap = 0.3, Arc = 90;         // how high he jumps, seconds up and down, the throw's curve

static CGImageRef image(NSString *art) {
  NSArray<NSString *> *rows = [art componentsSeparatedByString:@"\n"];
  int width = (int)rows[0].length, height = (int)rows.count;
  CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, 0, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  for (int y = 0; y < height; y++)
    for (int x = 0; x < width; x++) {
      unsigned color = 0x140c08;
      switch ([rows[y] characterAtIndex:x]) {
      case '.': continue;
      case 'o': color = 0xc07a45; break;
      case 'd': color = 0x754a30; break;
      case 'w': color = 0xf6f0e6; break;
      case 'm': color = 0x41383a; break;
      case 'e': color = 0xffc884; break;
      case 'p': color = 0xff8fa3; break;
      case 'h': color = 0xff4d6d; break;
      case 'f': color = 0xff5a3c; break;
      case 's': color = 0x8f8f8f; break;
      }
      CGContextSetRGBFillColor(context, (color >> 16) / 255.0, (color >> 8 & 255) / 255.0, (color & 255) / 255.0, 1);
      CGContextFillRect(context, CGRectMake(x, height - 1 - y, 1, 1));
    }
  CGImageRef result = CGBitmapContextCreateImage(context);
  CGContextRelease(context), CGColorSpaceRelease(space);
  return result;
}

#ifndef NO_MAIN
// How often he visits, and how long he sleeps: the shortest and the longest time, in minutes.
static const struct {
  __unsafe_unretained NSString *name;
  double least, most;
} Visits[] = {
    {@"Often (every 2 to 5 minutes)", 2, 5},
    {@"Sometimes (every 5 to 15 minutes)", 5, 15},
    {@"Rarely (every 30 to 60 minutes)", 30, 60},
    {@"Only When Called", INFINITY, INFINITY},
};
static const int Choices = sizeof Visits / sizeof *Visits;

static enum { Away, Peeking, Going, Sniffing, Sitting, Bowing, Spinning, Sleeping, Stretching, Fetching, Happy, Carried, Falling, Floating } state;
enum { Walking1, Walking2, Sitting1, Sitting2, Twitching, Napping1, Napping2, Running1, Running2, Sniffing1, Sniffing2, Bowing1, Bowing2, Frames };
static CGImageRef frames[Frames][2], discs[2]; // each with his eyes open and closed
static int showing; // the frame on screen
static NSPanel *panel, *flying;
static CALayer *dog, *heart, *woof, *parachute, *toy, *disc; // toy is the frisbee in his mouth, disc the one in the air
static CADisplayLink *ticker;
static NSRect screen;                   // y is the ground
static double x, y, falling, direction; // y is how high he is above the ground
static double now, passed, until;       // the time, since the last step, and when he's done with what he's doing
static double goal, speed;              // where he's going
static double opened;                   // when the parachute opened
static struct {
  int state;
  double value, pace; // how long, or where to and how fast
} plan[16]; // what he does next
static int next, planned;
static int pets, caught; // in a row
static double bed = -1;  // where he sleeps, if it's not the corner
static bool sleepy;      // he was picked up in his sleep
static struct {
  NSPoint from, to; // above the ground
  double dog, began, takes;
} toss;
static bool bored, held, hidden, asleep; // bored: he has already sat down for this pointer
static int chain;                        // the current chain of steps; an older one stops

static NSString *drawing(int frame) { return (NSString *const[]){Walk1, Walk2, Sit1, Sit2, Sit3, Nap1, Nap2, Run1, Run2, Sniff1, Sniff2, Bow1, Bow2}[frame]; }
static double idle(void) { return CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateCombinedSessionState, kCGAnyInputEventType); }
static bool chance(int percent) { return arc4random_uniform(100) < (unsigned)percent; }
static double between(double low, double high) { return low + (high - low) * arc4random_uniform(1001) / 1000; }

static int visits(void) { return MIN(MAX((int)[NSUserDefaults.standardUserDefaults integerForKey:@"visits"], 0), Choices - 1); }
static double gap(void) { return isinf(Visits[visits()].least) ? INFINITY : between(Visits[visits()].least, Visits[visits()].most) * 60; }

// Where his mouth is, from his bottom left corner.
static NSPoint mouth(int frame) {
  double column = frame >= Sitting1 && frame <= Twitching ? 22 : 23.5, row = frame == Running2 ? 10.5 : 9.5;
  return NSMakePoint((direction > 0 ? column : Columns - column) * Scale, (Rows - row) * Scale);
}

// Takes clicks only while the pointer is on him. By itself, macOS would also count the gaps around him.
static void aim(NSPoint pointer) {
  double column = (pointer.x - x) / Scale, row = (Height - (pointer.y - NSMinY(screen) - y)) / Scale;
  if (direction < 0) column = Columns - column;
  bool on = held;
  NSArray<NSString *> *rows = [drawing(showing) componentsSeparatedByString:@"\n"];
  for (int dy = -1; dy <= 1 && !on; dy++)
    for (int dx = -1; dx <= 1 && !on; dx++) {
      int c = (int)floor(column) + dx, r = (int)floor(row) + dy;
      on = c >= 0 && c < Columns && r >= 0 && r < Rows && [rows[r] characterAtIndex:c] != '.';
    }
  if (panel.ignoresMouseEvents == on) panel.ignoresMouseEvents = !on;
}

static void move(void) { [panel setFrameOrigin:NSMakePoint(round(x - Side), NSMinY(screen) + round(y))]; }

static void draw(int frame) {
  showing = frame;
  double left = until - now;
  NSPoint holds = mouth(frame);
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  bool blink = fmod(now, 3.1) < 0.13 || fmod(now, 7.3) < 0.13;
  dog.contents = (__bridge id)frames[frame][blink];
  dog.affineTransform = CGAffineTransformMakeScale(direction, 1);
  toy.position = CGPointMake(Side + holds.x, holds.y);
  heart.opacity = state == Happy || state == Spinning ? MIN(1, left * 2.5) : 0;
  heart.position = CGPointMake(Side + Width / 2 + direction * 18, Height + 21 - left * 9);
  woof.hidden = state != Bowing || fmod(left, 0.8) < 0.3;
  woof.position = CGPointMake(Side + Width / 2 + direction * 8, Height + 6);
  parachute.hidden = state != Floating;
  parachute.position = CGPointMake(Side + Width / 2 - direction * 6, 10 * Scale); // on his back
  double size = MIN(1, 0.2 + (now - opened) * 4);
  parachute.affineTransform = CGAffineTransformMakeScale(size, size);
  [CATransaction commit];
  move();
}

static void carry(bool frisbee) {
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  toy.hidden = !frisbee;
  [CATransaction commit];
}

// The screen with this point, from the top of the Dock if that's showing.
static void standOn(NSPoint point) {
  NSScreen *on = NSScreen.screens.firstObject;
  for (NSScreen *each in NSScreen.screens)
    if (NSMouseInRect(point, each.frame, NO)) on = each;
  screen = NSMakeRect(NSMinX(on.frame), NSMinY(on.visibleFrame), NSWidth(on.frame), 0);
  [ticker invalidate];
  ticker = [on displayLinkWithTarget:panel.contentView selector:@selector(tick)];
  ticker.paused = YES;
  [ticker addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

static void gone(void) { state = Away, until = now + gap(), [panel orderOut:nil], [flying orderOut:nil]; }

static double edge(double way) { return way < 0 ? NSMinX(screen) - Width - Side : NSMaxX(screen) + Side; } // just out of view

static void sit(double seconds) { state = Sitting, y = 0, until = now + seconds; }

static void head(double to, double pace) { state = Going, y = 0, goal = to, speed = pace, direction = to > x ? 1 : -1; }

static void leave(double pace) {
  next = planned = 0;
  head(edge(x + Width / 2 < NSMidX(screen) ? -1 : 1), pace);
}

static void forget(void) { next = planned = 0; }
static void then(int what, double value, double pace) { plan[planned].state = what, plan[planned].value = value, plan[planned++].pace = pace; }

static void sleepHere(void) { state = Sleeping, y = 0, until = now + gap(); }

static void toBed(void) {
  double corner = NSMaxX(screen) - Width - 8;
  forget(), then(Going, bed < 0 ? corner : MIN(MAX(bed, NSMinX(screen)), corner), Trot), then(Sleeping, gap(), 0);
}

// On to the next thing he planned. With nothing left to do, he's off, or off to bed.
static void proceed(void) {
  if (next == planned) {
    if (isinf(Visits[visits()].least) || (idle() < 180 && chance(50))) return leave(toy.hidden && chance(40) ? Trot : Run);
    toBed();
  }
  int what = plan[next].state;
  double value = plan[next].value, pace = plan[next++].pace;
  if (what == Going) head(value, pace);
  else if (what == Away) x = value, proceed(); // to the other side, out of view
  else state = what, y = 0, until = now + value;
}

// Somewhere else on the screen, for a good run.
static double elsewhere(void) { return NSMinX(screen) + NSWidth(screen) * (x + Width / 2 < NSMidX(screen) ? between(0.6, 0.85) : between(0.1, 0.35)); }

// Throws the frisbee, for him to catch when his mouth is at this x. He's there just in time.
static void throw(NSPoint from, double to) {
  direction = to > x + Width / 2 ? 1 : -1;
  NSPoint holds = mouth(Running1);
  toss.from = from, toss.to = NSMakePoint(to, Jump + holds.y);
  toss.dog = x, toss.began = now;
  toss.takes = MAX(0.3 + fabs(to - holds.x - x) / Run, 1);
  state = Fetching, y = 0;
  forget(), carry(false);
}

// Ready for something new, from just out of view if he wasn't there. Not while he's in the air or in your hand.
static bool ready(NSPoint pointer) {
  now = CACurrentMediaTime(), hidden = false;
  if (held || state == Falling || state == Floating) return false;
  [flying orderOut:nil];
  forget(), y = 0;
  if (state == Away) {
    standOn(pointer);
    x = edge(pointer.x < NSMidX(screen) ? -1 : 1);
    carry(false);
    [panel orderFrontRegardless];
  }
  return true;
}

static void call(void) {
  NSPoint pointer = NSEvent.mouseLocation;
  if (!ready(pointer)) return;
  bored = true; // no stopping on the way
  then(Going, MIN(MAX(pointer.x - Width / 2, NSMinX(screen) + 10), NSMaxX(screen) - Width - 10), Run);
  then(Bowing, 1.6, 0), then(Sitting, 8, 0);
  proceed();
}

static void goToBed(void) {
  if (!ready(NSEvent.mouseLocation)) return;
  bored = true;
  toBed(), proceed();
}

static void throwFromPointer(void) {
  NSPoint pointer = NSEvent.mouseLocation;
  if (!ready(pointer)) return;
  // Somewhere in view, a good run away from him and from the pointer.
  double to = NSMidX(screen), best = -1;
  for (int i = 0; i < 12; i++) {
    double at = NSMinX(screen) + NSWidth(screen) * between(0.15, 0.85), run = MIN(fabs(at - x), fabs(at - pointer.x));
    if (run > best) best = run, to = at;
    if (best > 400) break;
  }
  throw(NSMakePoint(pointer.x, MAX(0, pointer.y - NSMinY(screen))), to);
}

static void visit(void) {
  standOn(NSEvent.mouseLocation);
  double way = chance(50) ? 1 : -1, left = NSMinX(screen), width = NSWidth(screen);
  double in = between(0.12, 0.3) * width, near = way > 0 ? left + in : left + width - in - Width;
  double far = way > 0 ? left + width * 0.75 : left + width * 0.2;
  x = edge(-way), y = 0, direction = way, pets = caught = 0;
  forget(), carry(false);
  [panel orderFrontRegardless];
  if (idle() > 180) return x = edge(1), proceed(); // you're away, so straight to bed
  if (chance(40)) return throw(NSMakePoint(edge(-way), 150), way > 0 ? left + between(0.4, 0.8) * width : left + between(0.2, 0.6) * width);

  then(Peeking, 2.8, 0);
  int kind = (int)arc4random_uniform(4);
  if (kind == 0) { // has a look around
    then(Going, near, Stroll), then(Sniffing, between(1.5, 3), 0);
    then(Going, near + way * between(60, 200), Stroll), then(Sitting, between(4, 7), 0);
  } else if (kind == 1) { // comes to see what you're doing
    then(Going, near - way * in / 2, Stroll);
    then(Going, MIN(MAX(NSEvent.mouseLocation.x - Width / 2, left + 30), left + width - Width - 30), Trot);
    then(Sitting, 5, 0), then(Bowing, 1.6, 0);
  } else if (kind == 2) { // wants to play
    then(Going, near, Stroll), then(Bowing, 1.6, 0), then(Going, far, Run), then(Going, near, Run);
    then(Spinning, 1.2, 0), then(Sitting, 3, 0);
  } else { // ducks away, and comes flying in from the other side
    then(Going, edge(-way), Run), then(Away, edge(way), 0), then(Going, far, Run);
    then(Bowing, 1.6, 0), then(Sitting, 2, 0);
  }
  proceed();
}

static void fetch(void) {
  double time = now - toss.began, part = time / toss.takes, leap = (time - toss.takes) / Leap;
  if (part < 1) {
    double glide = 1 - pow(1 - part, 1.5); // fast at first
    NSPoint at = NSMakePoint(toss.from.x + (toss.to.x - toss.from.x) * glide,
                             toss.from.y + (toss.to.y - toss.from.y) * part + 4 * Arc * part * (1 - part));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    disc.contents = (__bridge id)discs[(int)(time * 14) % 2];
    [CATransaction commit];
    [flying setFrameOrigin:NSMakePoint(round(at.x - Disc.width / 2), round(NSMinY(screen) + at.y - Disc.height / 2))];
    if (!flying.visible) [flying orderFrontRegardless];
    double run = MAX(0, (time - 0.3) / (toss.takes - 0.3)); // he starts a moment after it's thrown
    x = toss.dog + (toss.to.x - mouth(Running1).x - toss.dog) * run;
  } else {
    if (toy.hidden) carry(true), [flying orderOut:nil];
    x += direction * Run * 0.6 * passed;
  }
  y = fabs(leap) < 1 ? Jump * (1 - leap * leap) : 0;
  draw(y > 0 ? Running1 : time < 0.3 ? Walking2 : Running1 + (int)(time * 10) % 2);
  if (leap < 1) return;
  // Got it! Now he shows it to you, or he's off with it. After a few in a row he needs a breather.
  bool tired = ++caught % 4 == 0;
  if (tired) then(Sleeping, 6, 0), then(Sitting, 1, 0);
  if ((tired || chance(40)) && x > NSMinX(screen) && x < NSMaxX(screen) - Width) sit(2.5);
  else forget(), head(edge(direction), Run);
}

// One step. Returns the seconds until the next, 0 for the screen's next frame.
static double step(void) {
  bool inside = x > NSMinX(screen) + 20 && x < NSMaxX(screen) - Width - 20;
  NSPoint pointer = NSEvent.mouseLocation;
  double off = pointer.x - (x + Width / 2);
  bool near = fabs(off) < Width && pointer.y < NSMinY(screen) + Height + 40 && pointer.y >= NSMinY(screen);
  if (!near) bored = false;
  switch (state) {
  case Away:
    if (now < until) return MIN(until - now, 30);
    visit();
    return 0;
  case Peeking: { // out, back a little, and out again
    double time = 2.8 - (until - now);
    double out = time < 0.5 ? time * 2 : time < 1.2 ? 1 : time < 1.4 ? 1 - (time - 1.2) * 3.5 : time < 1.7 ? 0.3 : MIN(1, 0.3 + (time - 1.7) * 3.5);
    x = (direction > 0 ? NSMinX(screen) - Width : NSMaxX(screen)) + direction * 39 * out * out * (3 - 2 * out);
    draw(Walking2);
    if (now > until) proceed();
    return 0;
  }
  case Going:
    x += direction * MIN(speed * passed, fabs(goal - x));
    draw(speed < Run ? Walking1 + (int)(now * (speed < Trot ? 4 : 7)) % 2 : Running1 + (int)(now * 10) % 2);
    if (x == goal) {
      if (next < planned || (x > NSMinX(screen) - Width && x < NSMaxX(screen))) proceed();
      else {
        gone();
        return 1;
      }
    } else if (speed < Run && inside && near && !bored) bored = true, forget(), sit(4); // oh, it's you
    return 0;
  case Sniffing:
    draw(Sniffing1 + (int)(now * 5) % 2);
    if (now > until) proceed();
    return 0.1;
  case Bowing:
    draw(Bowing1 + (int)(now * 8) % 2);
    if (now > until) proceed();
    return 0.06;
  case Spinning:
    direction = (int)(now * 8) % 2 ? 1 : -1;
    y = fabs(sin((until - now) * 2.5 * M_PI)) * 10;
    draw(Running2);
    if (now > until) proceed();
    return 0;
  case Sleeping:
    if (!toy.hidden) carry(false);
    draw(Napping1 + (int)(now / 1.5) % 2);
    if (now > until && idle() < 180) state = Stretching, until = now + 1.5, next == planned ? then(Sitting, 3, 0) : (void)0;
    return 0.25;
  case Stretching:
    draw(Bowing1);
    if (now > until) proceed();
    return 0.1;
  case Fetching:
    fetch();
    return 0;
  case Sitting:
    if (!held && fabs(off) > Width) direction = off < 0 ? -1 : 1; // he keeps an eye on your pointer
    draw(fmod(now, 4.7) < 0.4 ? Twitching : Sitting1 + (int)(now * 3) % 2);
    if (!held && now > until) proceed();
    return 0.1;
  case Happy:
    y = fabs(sin((until - now) * 2 * M_PI)) * 12;
    draw(Sitting1 + (int)(now * 10) % 2);
    if (now > until) {
      forget();
      if (chance(40)) then(Bowing, 1.6, 0), then(Going, elsewhere(), Run), then(Sitting, 3, 0); // again!
      sit(3);
    }
    return 0;
  case Carried:
    draw(Walking1 + (int)(now * 8) % 2); // kicking
    return 0.06;
  case Falling:
    falling -= 1440 * passed;
    y += falling * passed;
    if (y <= 0) {
      y = 0;
      falling = falling < -270 ? falling * -0.35 : 0;
      if (falling == 0 && sleepy) bed = x, sleepHere();
      else if (falling == 0) sit(2);
    } else if (falling < -380) state = Floating, opened = now; // he was dropped from high up
    draw(Walking2);
    return 0;
  case Floating:
    falling += (-170 - falling) * MIN(1, 8 * passed); // the parachute slows him down
    y += falling * passed;
    x = MIN(MAX(x + cos((now - opened) * 2.2) * 45 * passed, NSMinX(screen)), NSMaxX(screen) - Width); // swaying
    if (y <= 0) leave(Run);
    draw(y > 0 ? Walking1 + (int)(now * 3) % 2 : Running2);
    return 0;
  }
}

static void go(int mine) {
  if (mine != chain) return;
  double time = CACurrentMediaTime();
  passed = MIN(time - now, 0.05), now = time;
  double wait = step();
  if (state != Away) aim(NSEvent.mouseLocation);
  ticker.paused = wait > 0;
  if (wait > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, wait * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ go(mine); });
}

static void update(void) {
  chain++;
  if (hidden) gone();
  if (!hidden && !asleep) go(chain);
  else ticker.paused = YES;
}

static void command(NSString *what) {
  if ([what isEqual:@"throw"]) throwFromPointer();
  else if ([what isEqual:@"bed"]) goToBed();
  else if ([what isEqual:@"hide"] && !hidden) held = false, hidden = true;
  else call(); // also to show him again
  update();
}

static NSString *const Commands = @"io.github.daschinmoy21.bonnie.command";
static const double Bar = 36; // the menu bar, or whatever is there instead

@interface App : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property NSMenu *menu;
@property NSStatusItem *item;
@property BOOL agent; // started by launchd, which takes care of opening it at login
@end
@implementation App
- (void)command:(NSMenuItem *)sender { command(sender.representedObject); }
- (void)visits:(NSMenuItem *)sender {
  [NSUserDefaults.standardUserDefaults setInteger:sender.tag forKey:@"visits"];
  now = CACurrentMediaTime();
  if (state == Away || state == Sleeping) until = now + gap(), update();
}
- (void)login:(NSMenuItem *)sender {
  NSError *error;
  SMAppService *login = SMAppService.mainAppService;
  if (login.status == SMAppServiceStatusEnabled ? [login unregisterAndReturnError:&error] : [login registerAndReturnError:&error]) return;
  [NSApp activateIgnoringOtherApps:YES];
  [[NSAlert alertWithError:error] runModal];
}

- (NSMenuItem *)add:(NSString *)title to:(NSMenu *)menu does:(SEL)action with:(NSString *)what {
  NSMenuItem *item = [menu addItemWithTitle:title action:action keyEquivalent:@""];
  item.target = action == @selector(terminate:) ? NSApp : self;
  item.representedObject = what;
  return item;
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
  [menu removeAllItems];
  [self add:hidden ? @"Show Bonnie" : state == Sleeping ? @"Wake Bonnie" : @"Call Bonnie" to:menu does:@selector(command:) with:@"call"];
  [self add:@"Throw a Frisbee" to:menu does:@selector(command:) with:@"throw"];
  if (state != Sleeping) [self add:@"Send to Bed" to:menu does:@selector(command:) with:@"bed"];
  if (!hidden) [self add:@"Hide Bonnie" to:menu does:@selector(command:) with:@"hide"];
  [menu addItem:NSMenuItem.separatorItem];
  [menu addItem:[NSMenuItem sectionHeaderWithTitle:@"Visits"]];
  for (int i = 0; i < Choices; i++) {
    NSMenuItem *item = [self add:Visits[i].name to:menu does:@selector(visits:) with:nil];
    item.tag = i;
    item.state = i == visits();
  }
  [menu addItem:NSMenuItem.separatorItem];
  if (!self.agent)
    [self add:@"Open at Login" to:menu does:@selector(login:) with:nil].state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
  [self add:@"Quit Bonnie" to:menu does:@selector(terminate:) with:nil];
}

// From another program, at the pointer.
- (void)received:(NSNotification *)note {
  if (![note.object isEqual:@"menu"]) return command(note.object);
  NSPoint at = NSEvent.mouseLocation;
  for (NSScreen *screen in NSScreen.screens)
    if (NSMouseInRect(at, screen.frame, NO)) at.y = MIN(at.y, NSMaxY(screen.frame) - Bar);
  [self.menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(at.x - 12, at.y) inView:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
  command(@"call");
  return NO;
}
@end
static App *app;

@interface Bonnie : NSView
@end
@implementation Bonnie {
  NSPoint grip;
}
- (void)tick { go(chain); }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)mouseDown:(NSEvent *)event {
  grip = event.locationInWindow;
  held = true;
  sleepy = state == Sleeping;
  [flying orderOut:nil];
  forget(), state = Sitting, update(); // hold still
}
- (void)mouseDragged:(NSEvent *)event {
  NSPoint pointer = [self.window convertPointToScreen:event.locationInWindow];
  if (state != Carried && hypot(event.locationInWindow.x - grip.x, event.locationInWindow.y - grip.y) < 4) return;
  x = pointer.x - grip.x + Side, y = MAX(0, pointer.y - grip.y - NSMinY(screen));
  if (state != Carried) state = Carried, update();
  move();
}
- (void)rightMouseDown:(NSEvent *)event { [NSMenu popUpContextMenu:app.menu withEvent:event forView:self]; }
- (void)mouseUp:(NSEvent *)event {
  held = false;
  if (state != Carried && y < 13) { // not caught in mid-air
    double time = CACurrentMediaTime();
    pets = time < until + 3 ? pets + 1 : 1; // not long after the last one
    y = 0, until = time + 1.5, state = Happy;
    if (pets % 4 == 0) { // he can't contain himself
      state = Spinning;
      double to = elsewhere();
      then(Going, to, Run), then(Going, x, Run), then(Sitting, 3, 0);
    }
    update();
    return;
  }
  double height = NSMinY(screen) + y;
  standOn(NSMakePoint(x + Width / 2, height + Height / 2));
  x = MIN(MAX(x, NSMinX(screen)), NSMaxX(screen) - Width), y = MAX(0, height - NSMinY(screen));
  falling = 0, state = Falling, update();
}
@end

static NSPanel *window(NSSize size) {
  NSPanel *result = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, size.width, size.height)
                                               styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                 backing:NSBackingStoreBuffered
                                                   defer:NO];
  result.opaque = result.hasShadow = result.hidesOnDeactivate = NO;
  result.backgroundColor = NSColor.clearColor;
  result.ignoresMouseEvents = YES; // for him, until the pointer is on him, see aim
  result.level = NSStatusWindowLevel;
  // On every Space, but not over full-screen apps.
  result.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary |
                              NSWindowCollectionBehaviorIgnoresCycle;
  result.contentView = [Bonnie new];
  result.contentView.wantsLayer = YES;
  return result;
}

static CALayer *layer(NSPanel *in, NSSize size, CGImageRef contents) {
  CALayer *result = [CALayer layer];
  result.frame = NSMakeRect(0, 0, size.width, size.height);
  result.contents = (__bridge id)contents;
  result.magnificationFilter = kCAFilterNearest;
  [in.contentView.layer addSublayer:result];
  return result;
}

int main(int argc, char **argv) {
  @autoreleasepool {
    NSString *option = argc > 1 ? @(argv[1]) : @"";
    bool agent = [option isEqual:@"--agent"];
    NSDistributedNotificationCenter *others = NSDistributedNotificationCenter.defaultCenter;
    if ([@[@"call", @"throw", @"bed", @"hide", @"menu"] containsObject:option]) {
      [others postNotificationName:Commands object:option userInfo:nil deliverImmediately:YES];
      return 0;
    }
    // There's only one Bonnie. The one launchd starts stays; any other lets the one that's there know.
    NSString *identifier = NSBundle.mainBundle.bundleIdentifier;
    for (NSRunningApplication *other in identifier ? [NSRunningApplication runningApplicationsWithBundleIdentifier:identifier] : @[]) {
      if (other.processIdentifier == getpid()) continue;
      if (agent) {
        kill(other.processIdentifier, SIGTERM);
        continue;
      }
      [others postNotificationName:Commands object:@"call" userInfo:nil deliverImmediately:YES];
      return 0;
    }

    [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"visits" : @1}];
    for (int i = 0; i < Frames; i++) {
      frames[i][0] = image(drawing(i));
      frames[i][1] = image([drawing(i) stringByReplacingOccurrencesOfString:@"e" withString:@"m"]);
    }
    discs[0] = image(Disc1), discs[1] = image(Disc2);

    panel = window(NSMakeSize(Width + 2 * Side, Height + Above));
    parachute = layer(panel, NSMakeSize(26 * Scale, 22 * Scale), image(Parachute));
    parachute.anchorPoint = CGPointMake(0.5, 0);
    parachute.hidden = YES;
    toy = layer(panel, Disc, discs[0]); // behind his snout
    toy.hidden = YES;
    dog = layer(panel, NSMakeSize(Width, Height), frames[0][0]);
    dog.position = CGPointMake(Side + Width / 2, Height / 2);
    heart = layer(panel, NSMakeSize(7 * 2, 6 * 2), image(Heart));
    heart.opacity = 0;
    CGImageRef bark = image(Woof);
    woof = layer(panel, NSMakeSize(CGImageGetWidth(bark) * 2, CGImageGetHeight(bark) * 2), bark);
    woof.anchorPoint = CGPointMake(0.5, 0);
    woof.hidden = YES;
    flying = window(Disc);
    disc = layer(flying, Disc, discs[0]);

    app = [App new];
    app.agent = agent;
    app.menu = [NSMenu new];
    app.menu.delegate = app;
    app.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    app.item.button.image = [NSImage imageWithSystemSymbolName:@"pawprint.fill" accessibilityDescription:@"Bonnie"];
    app.item.menu = app.menu;
    NSApp.delegate = app;
    [others addObserver:app selector:@selector(received:) name:Commands object:nil
        suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];

    NSNotificationCenter *center = NSWorkspace.sharedWorkspace.notificationCenter;
    [center addObserverForName:NSWorkspaceScreensDidSleepNotification object:nil queue:nil
                    usingBlock:^(NSNotification *note) { asleep = true, update(); }];
    [center addObserverForName:NSWorkspaceScreensDidWakeNotification object:nil queue:nil
                    usingBlock:^(NSNotification *note) { asleep = false, update(); }];
    // His screen may be gone, so he starts over.
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidChangeScreenParametersNotification object:nil queue:nil
                                                usingBlock:^(NSNotification *note) {
                                                  held = false, bed = -1, gone(), update();
                                                }];
    if (isinf(gap())) until = INFINITY; // otherwise he comes to say hello
    update();
    [NSApp run];
  }
}
#endif
