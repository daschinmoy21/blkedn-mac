// Bonnie, a very fun dog, drops by at the bottom of the screen every now and then. He peeks in from the edge, strolls
// and sniffs around, comes to see what you're doing, or asks you to play and dashes about. Or he chases a frisbee and
// catches it. Then he's off again, or he goes to sleep in the bottom right corner. If he's in the way there, drag him
// somewhere else and he sleeps on; from then on that's his spot. A click wakes him up.
// Click to pet him, and keep petting to make him spin. Drag to carry him; from high up he comes down by parachute.
// Only he takes clicks, not the gaps around him. When you're away he sleeps.
//
// Opening the app again calls him. So does `Bonnie call`; there's also throw, bed, hide and menu, for keyboard
// shortcuts. They reach the Bonnie that's already running.
//
// He joins you in his corner: with a laptop at his desk when you work, in front of the TV when you watch something, and
// with his headphones on when there's music. Work takes long, so he has breaks. around.h finds out what you're doing.
//
// He's not the only one: any pet can be added as a text file with its pictures, see pet.h. `Bonnie check` looks one
// over and draws it, and `Bonnie add` adds it.
#import <Carbon/Carbon.h>
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

#import "around.h"
#import "board.h"
#import "pets.h"

static const double Width = Columns * Scale, Height = Rows * Scale;
static const double Side = 15, Above = 42;                   // room for the frisbee in his mouth, and for the parachute
static const NSSize Disc = {13 * Scale, 5 * Scale};
static const double Stroll = 75, Trot = 210, Run = 640;      // points a second
static const double Jump = 78, Leap = 0.3, Arc = 90;         // how high he jumps, seconds up and down, the throw's curve

// How often he visits, and how long he sleeps: the shortest and the longest time, in minutes.
static const struct {
  __unsafe_unretained NSString *name, *about;
  double least, most;
} Visits[] = {
    {@"Often", @"Every 2 to 5 minutes", 2, 5},
    {@"Sometimes", @"Every 5 to 15 minutes", 5, 15},
    {@"Rarely", @"Every 30 to 60 minutes", 30, 60},
    {@"Called", @"Only when called", INFINITY, INFINITY},
};
static const int Choices = sizeof Visits / sizeof *Visits;

static enum { Away, Peeking, Going, Sniffing, Sitting, Bowing, Spinning, Sleeping, Stretching, Fetching, Happy, Carried, Falling, Floating, Joining } state;
static Pet *pet;
static CGImageRef discs[2], scenes[2][3], frames[Frames][2]; // each with his eyes open and closed
static int showing; // the frame on screen
static NSPanel *panel, *flying, *furniture;
static CALayer *dog, *heart, *woof, *parachute, *toy, *disc, *notes[2], *snores[3], *scene; // toy is the frisbee in his mouth, disc the one in the air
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
static double bed = NAN; // where he sleeps, if it's not the corner. Left of the main screen it's below 0
static int settled;      // Sleeping or Joining, if that's what he was doing when he was picked up
static bool sent;        // to bed, by you
static bool music;       // is playing
static int doing;        // what you are: Work, Film or Nothing
static double shift, rested; // until when he works, and when his break is over
static struct {
  NSPoint from, to; // above the ground
  double dog, began, takes;
} toss;
static bool bored, held, hidden, asleep; // bored: he has already sat down for this pointer
static int chain;                        // the current chain of steps; an older one stops

static double idle(void) { return CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateCombinedSessionState, kCGAnyInputEventType); }
static bool chance(int percent) { return arc4random_uniform(100) < (unsigned)percent; }
static double between(double low, double high) { return low + (high - low) * arc4random_uniform(1001) / 1000; }

static int visits(void) { return MIN(MAX((int)[NSUserDefaults.standardUserDefaults integerForKey:@"visits"], 0), Choices - 1); }
static double gap(void) { return isinf(Visits[visits()].least) ? INFINITY : between(Visits[visits()].least, Visits[visits()].most) * 60; }

// What he does along with you.
static int joined(void) { return doing == Work && now < rested ? Nothing : doing; }
static bool joins(void) { return music || joined(); }

// Where his mouth is, from his bottom left corner.
static NSPoint mouth(int frame) {
  NSPoint at = pet->mouths[frame];
  return NSMakePoint((direction > 0 ? at.x : Columns - at.x) * Scale, (Rows - at.y) * Scale);
}

// Takes clicks only while the pointer is on him. By itself, macOS would also count the gaps around him.
static void aim(NSPoint pointer) {
  double column = (pointer.x - x) / Scale, row = (Height - (pointer.y - NSMinY(screen) - y)) / Scale;
  if (direction < 0) column = Columns - column;
  bool on = held;
  NSArray<NSString *> *rows = [pet->art[showing] componentsSeparatedByString:@"\n"];
  for (int dy = -1; dy <= 1 && !on; dy++)
    for (int dx = -1; dx <= 1 && !on; dx++) {
      int c = (int)floor(column) + dx, r = (int)floor(row) + dy;
      on = c >= 0 && c < Columns && r >= 0 && r < Rows && [rows[r] characterAtIndex:c] != '.';
    }
  if (panel.ignoresMouseEvents == on) panel.ignoresMouseEvents = !on;
}

// The desk or the TV in front of him.
static void furnish(int what) {
  if (!what) return [furniture orderOut:nil];
  CGImageRef picture = scenes[what - Work][(int)(now / 1.6) % 3];
  double width = CGImageGetWidth(picture) * Scale, height = CGImageGetHeight(picture) * Scale;
  scene.contents = (__bridge id)picture;
  scene.affineTransform = CGAffineTransformMakeScale(direction, 1);
  scene.frame = NSMakeRect(0, 0, width, height);
  [furniture setFrame:NSMakeRect(round(direction > 0 ? x + Width - 9 : x + 9 - width), NSMinY(screen), width, height) display:NO];
  if (!furniture.visible) [furniture orderFrontRegardless];
}

static void move(void) { [panel setFrameOrigin:NSMakePoint(round(x - Side), NSMinY(screen) + round(y))]; }

static void draw(int frame) {
  showing = frame;
  double left = until - now, top = Height - pet->top * Scale;
  NSPoint holds = mouth(frame);
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  bool blink = fmod(now, 3.1) < 0.13 || fmod(now, 7.3) < 0.13;
  dog.contents = (__bridge id)frames[frame][blink];
  dog.affineTransform = CGAffineTransformMakeScale(direction, 1);
  toy.position = CGPointMake(Side + holds.x, holds.y);
  heart.opacity = state == Happy || state == Spinning ? MIN(1, left * 2.5) : 0;
  heart.position = CGPointMake(Side + Width / 2 + direction * 18, top + 21 - left * 9);
  woof.hidden = state != Bowing || fmod(left, 0.8) < 0.3;
  woof.position = CGPointMake(Side + Width / 2 + direction * 8, top + 6);
  for (int i = 0; i < 2; i++) { // one after the other, up from his headphones
    double part = fmod(now / 2.4 + i * 0.5, 1);
    notes[i].hidden = state != Joining || !music || joined() == Film;
    notes[i].opacity = MIN(1, (1 - part) * 2);
    notes[i].position = CGPointMake(Side + Width / 2 + direction * (i ? -14 : 32) + round(sin(part * 9) * 2) * 2, top + round(part * 11) * 2);
  }
  for (int i = 0; i < 3; i++) { // up from his head, growing
    double part = fmod(now / 4.5 + i / 3.0, 1), size = 7 * (part < 0.3 ? 1 : part < 0.65 ? 1.5 : 2);
    snores[i].hidden = state != Sleeping;
    snores[i].opacity = MIN(1, MIN(part * 8, (1 - part) * 3));
    snores[i].bounds = CGRectMake(0, 0, size, size);
    snores[i].position = CGPointMake(Side + Width / 2 + direction * (20 + round(part * 9) * 2), Height - pet->low * Scale + 6 + round(part * 22) * 2);
  }
  parachute.hidden = state != Floating;
  parachute.position = CGPointMake(Side + Width / 2 - direction * 6, 10 * Scale); // on his back
  double size = MIN(1, 0.2 + (now - opened) * 4);
  parachute.affineTransform = CGAffineTransformMakeScale(size, size);
  furnish(state == Joining ? joined() : Nothing);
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

static void gone(void) { state = Away, until = now + gap(), [panel orderOut:nil], [flying orderOut:nil], [furniture orderOut:nil]; }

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

// Back to what he was doing when he was picked up, if he was asleep or with you. From now on that's here.
static bool settle(void) {
  if (settled == Sleeping) sleepHere();
  else if (settled == Joining) state = Joining, y = 0;
  else return false;
  bed = x;
  return true;
}

static double spot(void) {
  double corner = NSMaxX(screen) - Width - 8;
  return isnan(bed) ? corner : MIN(MAX(bed, NSMinX(screen)), corner);
}

static void toBed(void) { forget(), then(Going, spot(), Trot), then(Sleeping, gap(), 0); }

// On to the next thing he planned. With nothing left to do, he joins you, or he's off, or off to bed.
static void proceed(void) {
  if (next == planned && joins()) forget(), then(Going, spot(), Trot), then(Joining, 0, 0);
  else if (next == planned) {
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
  now = CACurrentMediaTime(), hidden = sent = false;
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
  bored = sent = true;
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
  if (joins()) return x = edge(spot() < NSMidX(screen) ? -1 : 1), proceed();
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
  // Got it! Now he shows it to you, or he's off with it, unless he was with you. After a few in a row he needs a breather.
  bool tired = ++caught % 4 == 0;
  if (tired) then(Sleeping, 6, 0), then(Sitting, 1, 0);
  if ((tired || joins() || chance(40)) && x > NSMinX(screen) && x < NSMaxX(screen) - Width) sit(2.5);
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
    if (now < until && !(joins() && !isinf(Visits[visits()].least))) return MIN(until - now, 30);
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
    if (now > until && idle() < 180) sent = false, state = Stretching, until = now + 1.5, next == planned ? then(Sitting, 3, 0) : (void)0;
    return 0.25;
  case Joining: {
    int with = joined();
    if (!toy.hidden) carry(false);
    if (with) direction = x + Width / 2 > NSMidX(screen) ? -1 : 1; // there's more room on that side
    else if (fabs(off) > Width) direction = off < 0 ? -1 : 1;
    draw((music && with != Film ? Music1 : Sitting1) + (int)(now * (with == Film ? 0.8 : 2)) % 2); // to the beat, more or less
    if (with == Work && now > shift) rested = now + gap(), shift = rested + gap();
    if (!joins()) sit(3);
    return 0.125;
  }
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
      if (falling == 0 && !settle()) sit(2);
    } else if (falling < -380) state = Floating, opened = now; // he was dropped from high up
    draw(Walking2);
    return 0;
  case Floating:
    falling += (-170 - falling) * MIN(1, 8 * passed); // the parachute slows him down
    y += falling * passed;
    x = MIN(MAX(x + cos((now - opened) * 2.2) * 45 * passed, NSMinX(screen)), NSMaxX(screen) - Width); // swaying
    if (y <= 0 && !settle()) joins() ? forget(), proceed() : leave(Run);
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

// Called every few seconds. He waits a little before he joins in or stops: sounds can be short, there are pauses
// between songs, and you may only be looking something up.
static void look(void) {
  static int plays, silent, maybe, times;
  bool alone = hidden || asleep || [NSUserDefaults.standardUserDefaults boolForKey:@"alone"], on = !alone && musicPlays();
  int seems = alone ? Nothing : NSApp.active ? maybe : activity();
  now = CACurrentMediaTime();
  bool before = joins();
  plays = on ? plays + 1 : 0, silent = on ? 0 : silent + 1;
  times = seems == maybe ? times + 1 : 1, maybe = seems;
  music = !alone && (music ? silent < 4 : plays > 1);
  if (doing != seems && (alone || times >= (seems == Film ? 2 : 5))) doing = seems, shift = MAX(now, rested) + gap();
  if (before || !joins()) return;
  if (state == Away) update();
  else if (state == Sleeping && !sent) state = Joining, update();
}

// Another pet, from now on. This one's pictures stay until the next step.
static void wear(Pet *chosen) {
  pet = chosen;
  for (int i = 0; i < Frames; i++)
    for (int shut = 0; shut < 2; shut++) CGImageRelease(frames[i][shut]), frames[i][shut] = picture(pet, i, shut);
  CGImageRef says = bubble(pet);
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  woof.contents = (__bridge id)says;
  woof.bounds = CGRectMake(0, 0, CGImageGetWidth(says) * 2, CGImageGetHeight(says) * 2);
  [CATransaction commit];
  CGImageRelease(says);
}

// The one that's chosen, or else Bonnie.
static Pet *current(void) {
  NSString *name = [NSUserDefaults.standardUserDefaults stringForKey:@"pet"];
  Pet *found = nil;
  for (Pet *each in allPets())
    if ([each->name isEqual:name] || (!found && [each->name isEqual:@"Bonnie"])) found = each;
  return found ?: allPets().firstObject;
}

static void command(NSString *what) {
  if ([what hasPrefix:@"pet "]) { // this one's turn
    [NSUserDefaults.standardUserDefaults setObject:[what substringFromIndex:4] forKey:@"pet"];
    held = false, gone(), wear(current()), call();
  } else if ([what isEqual:@"throw"]) throwFromPointer();
  else if ([what isEqual:@"bed"]) goToBed();
  else if ([what isEqual:@"hide"] && !hidden) held = false, hidden = true;
  else call(); // also to show him again
  update();
}

static NSString *const Commands = @"io.github.daschinmoy21.bonnie.command";

// The keys for him, from any app. With --agent something else takes care of them, a tiling window manager for example.
static const struct {
  __unsafe_unretained NSString *what, *does;
  UInt32 key, with;
} Shortcuts[] = {
    {@"call", @"Call", kVK_ANSI_C, optionKey},
    {@"throw", @"Throw frisbee", kVK_ANSI_D, optionKey},
    {@"hide", @"Hide or show", kVK_ANSI_D, optionKey | shiftKey},
};
static const int Keys = sizeof Shortcuts / sizeof *Shortcuts;
static bool works[3]; // another app may have it

static OSStatus pressed(EventHandlerCallRef next, EventRef event, void *data) {
  EventHotKeyID which;
  if (GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof which, NULL, &which) || which.id >= (UInt32)Keys) return eventNotHandledErr;
  command(Shortcuts[which.id].what);
  return noErr;
}

static void takeKeys(bool agent) {
  const EventTypeSpec press = {kEventClassKeyboard, kEventHotKeyPressed};
  if (!agent) InstallEventHandler(GetEventDispatcherTarget(), pressed, 1, &press, NULL, NULL);
  for (int i = 0; i < Keys; i++) {
    EventHotKeyRef key;
    works[i] = agent || !RegisterEventHotKey(Shortcuts[i].key, Shortcuts[i].with, (EventHotKeyID){'Bonn', i}, GetEventDispatcherTarget(), 0, &key);
  }
}

static const double Bar = 36; // the menu bar, or whatever is there instead

// What to tell an AI, so that it draws a pet: the skill, and Bonnie as an example.
static NSString *instructions(void) {
  NSString *skill = [NSString stringWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"SKILL" withExtension:@"md"] encoding:NSUTF8StringEncoding error:nil];
  NSString *bonnie = [NSString stringWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"Bonnie" withExtension:@"pet" subdirectory:@"Pets"] encoding:NSUTF8StringEncoding error:nil];
  NSRange start = [skill rangeOfString:@"\n# "]; // after what's only for Claude Code
  return say(@"I'm attaching photos of my pet. Please draw it for the Bonnie app, as explained here. Answer with the whole pet file in one code block.\n%@\n## Bonnie.pet\n\n```\n%@```\n",
             start.length ? [skill substringFromIndex:start.location] : skill, bonnie);
}

@interface App : NSObject <NSApplicationDelegate>
@property Sheet *sheet; // his menu
@property NSStatusItem *item;
@property BOOL agent; // started by launchd, which takes care of opening it at login
@property NSRunningApplication *before; // the app you were in
@end
@implementation App {
  Portrait *portrait;
  Words *status;
  NSString *shown;     // what the menu was made for
  NSTimer *refresh;
  NSPoint left;        // where you clicked when the menu went away, and when
  double since;
}
// He's never the app you're in, except to ask something. Your typing stays where it was.
- (void)handBack {
  if (!NSApp.active || NSApp.modalWindow || self.sheet.visible || !self.before) return;
  [NSApp yieldActivationToApplication:self.before];
  [self.before activateFromApplication:NSRunningApplication.currentApplication options:0];
}
- (void)applicationDidBecomeActive:(NSNotification *)note { [self handBack]; }
- (void)activated:(NSNotification *)note {
  NSRunningApplication *app = note.userInfo[NSWorkspaceApplicationKey];
  if (app.processIdentifier == getpid()) return;
  self.before = app;
  [self close];
}
- (NSModalResponse)ask:(NSAlert *)alert {
  [NSApp activateIgnoringOtherApps:YES];
  NSModalResponse answer = [alert runModal];
  [self handBack];
  return answer;
}
- (void)command:(Key *)sender {
  [self close];
  command(sender.what);
}
- (void)visits:(Key *)sender {
  [NSUserDefaults.standardUserDefaults setInteger:sender.tag forKey:@"visits"];
  now = CACurrentMediaTime(), rested = 0, shift = now + gap();
  if (state == Away || state == Sleeping) until = now + gap(), update();
  [self soon];
}
- (void)alone:(Key *)sender {
  [NSUserDefaults.standardUserDefaults setBool:sender.state == NSControlStateValueOff forKey:@"alone"];
  look();
  [self soon];
}
- (void)choose:(Key *)sender {
  command(say(@"pet %@", sender.what));
  [self soon];
}
- (void)addPet:(id)sender {
  [self close];
  NSPasteboard *clipboard = NSPasteboard.generalPasteboard;
  NSString *copied = [clipboard stringForType:NSPasteboardTypeString];
  Pet *found = copied.length < 1 << 20 && ![copied isEqual:instructions()] ? parse(copied ?: @"", NULL) : nil;
  NSAlert *alert = [NSAlert new];
  alert.messageText = found ? say(@"Add %@?", found->name) : @"Add your own pet";
  alert.informativeText = found ? say(@"You've copied a pet called %@.", found->name)
                                : @"An AI like Claude can draw your pet from photos.\n\n1. Click Copy Instructions.\n2. Paste them into a new chat, and attach a few photos of your pet.\n"
                                  @"3. Copy the whole answer, come back to Add a Pet, and click Paste Pet.\n\nIf someone gave you a .pet file, just open it.";
  if (found) alert.icon = enlarged(picture(found, Sitting1, false), 4);
  [alert addButtonWithTitle:found ? say(@"Add %@", found->name) : @"Copy Instructions"];
  if (!found) [alert addButtonWithTitle:@"Paste Pet"];
  [alert addButtonWithTitle:@"Cancel"];
  NSModalResponse answer = [self ask:alert];
  if (!found && answer == NSAlertFirstButtonReturn) [clipboard clearContents], [clipboard setString:instructions() forType:NSPasteboardTypeString];
  else if (answer == (found ? NSAlertFirstButtonReturn : NSAlertSecondButtonReturn)) [self take:found ? copied : [clipboard stringForType:NSPasteboardTypeString] ?: @""];
}
// Adds a pet from its text, and brings it on.
- (void)take:(NSString *)text {
  NSString *problem;
  Pet *new = [text isEqual:instructions()] ? nil : parse(text, &problem);
  if (new) problem = keep(new, text);
  if (new && !problem) return command(say(@"pet %@", new->name));
  NSAlert *alert = [NSAlert new];
  alert.messageText = new ? @"The pet couldn't be saved" : @"That isn't a finished pet yet";
  alert.informativeText = problem ?: @"What you've copied is still the instructions. Copy the AI's answer first.";
  [alert addButtonWithTitle:@"OK"];
  if (!new && problem) [alert addButtonWithTitle:@"Copy for the AI"].toolTip = @"Paste it into the same chat, to have it fixed";
  if ([self ask:alert] != NSAlertSecondButtonReturn) return;
  [NSPasteboard.generalPasteboard clearContents];
  [NSPasteboard.generalPasteboard setString:say(@"The Bonnie app can't use that yet: %@ Please fix it, and answer with the whole pet file again.", problem) forType:NSPasteboardTypeString];
}
- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)files {
  for (NSURL *file in files) [self take:[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil] ?: @""];
}
- (void)removePet:(id)sender {
  [NSFileManager.defaultManager trashItemAtURL:fileFor(pet) resultingItemURL:nil error:nil];
  gone(), wear(current()), update();
  [self soon];
}
- (void)login:(Key *)sender {
  NSError *error;
  SMAppService *login = SMAppService.mainAppService;
  if (login.status == SMAppServiceStatusEnabled ? [login unregisterAndReturnError:&error] : [login registerAndReturnError:&error]) return [self soon];
  [self close];
  [self ask:[NSAlert alertWithError:error]];
}

// What he's up to.
- (NSString *)doing {
  if (hidden) return @"Hiding";
  switch (state) {
  case Away: return isinf(Visits[visits()].least) ? @"Waits for your call" : @"Out exploring";
  case Sleeping: return @"Fast asleep";
  case Joining: return joined() == Work ? @"Working with you" : joined() == Film ? @"Watching with you" : @"Listening with you";
  case Fetching: return @"After the frisbee";
  case Sitting:
  case Happy: return @"Here with you";
  case Bowing:
  case Spinning: return @"Wants to play";
  case Sniffing: return @"Sniffing around";
  case Floating: return @"Coming down";
  default: return @"On the move";
  }
}

// Once the button that was clicked is done.
- (void)soon { [self performSelector:@selector(live) withObject:nil afterDelay:0]; }

// Draws him as he is now, and makes the menu again if something else is in it.
- (void)live {
  double time = CACurrentMediaTime();
  bool sleeps = state == Sleeping && !hidden, listens = state == Joining && music && joined() != Film;
  NSArray<NSString *> *rows = [pet->art[Sitting1] componentsSeparatedByString:@"\n"];
  int top = 0, right = 0;
  NSCharacterSet *drawn = [NSCharacterSet characterSetWithCharactersInString:@"."].invertedSet;
  while ([rows[top] rangeOfCharacterFromSet:drawn].location == NSNotFound) top++;
  for (int i = top; i < MIN(top + Across - 1, Rows); i++) {
    NSRange last = [rows[i] rangeOfCharacterFromSet:drawn options:NSBackwardsSearch];
    if (last.length) right = MAX(right, (int)last.location);
  }
  NSString *wanted = say(@"%@ %d %d %d %d %d %d", pet->name, hidden, state == Sleeping, visits(), [NSUserDefaults.standardUserDefaults boolForKey:@"alone"],
                         !self.agent && SMAppService.mainAppService.status == SMAppServiceStatusEnabled, isYours(pet));
  if (![wanted isEqual:shown] && !NSEvent.pressedMouseButtons) shown = wanted, [self fill];
  portrait.from = NSMakePoint(right + 2 - Across, top - 1);
  portrait.picture = (__bridge id)frames[(listens ? Music1 : Sitting1) + (int)(time * (sleeps ? 0.6 : 2)) % 2][sleeps || fmod(time, 3.1) < 0.25];
  portrait.snores = sleeps;
  portrait.needsDisplay = YES;
  NSString *doing = [self doing];
  if ([status.accessibilityValue isEqual:doing]) return;
  Words *next = [Words say:doing at:status.frame.origin width:NSWidth(status.frame) dot:Dot ink:Dim];
  [status.superview replaceSubview:status with:next];
  status = next;
}

// Him at the top left with his name next to it, and everything you can do below.
- (void)fill {
  const double Wide = 340, Edge = 14, Gap = 8, inside = Wide - 2 * Edge, half = (inside - Gap) / 2, face = Across * 7 + 4 * Dot;
  NSString *chosen = [self.sheet.firstResponder isKindOfClass:Key.class] ? ((Key *)self.sheet.firstResponder).title : nil;
  Board *board = [Board new];
  __block double down = Edge;
  Key *(^key)(NSString *, NSRect, SEL) = ^(NSString *title, NSRect box, SEL action) {
    Key *result = [Key key:title in:box for:self does:action];
    [board addSubview:result];
    return result;
  };
  void (^head)(NSString *, NSString *) = ^(NSString *title, NSString *about) {
    down += 8;
    [board addSubview:[Words say:title at:NSMakePoint(Edge, down) width:inside dot:Dot ink:Ink]];
    double wide = spell(about, NSZeroPoint, Dot, nil);
    if (wide) [board addSubview:[Words say:about at:NSMakePoint(Edge + inside - wide, down) width:wide dot:Dot ink:Dim]];
    down += 18;
  };

  portrait = [[Portrait alloc] initWithFrame:NSMakeRect(Edge, down, face, face)];
  [board addSubview:portrait];
  double beside = Edge + face + 14, room = Wide - Edge - beside, dot = 6;
  while (dot > 3 && spell(pet->name, NSZeroPoint, dot, nil) > room) dot--;
  double first = round(down + (face - dot * 5 - 42) / 2);
  [board addSubview:[Words say:pet->name at:NSMakePoint(beside, first) width:room dot:dot ink:Ink]];
  NSBox *line = [[NSBox alloc] initWithFrame:NSMakeRect(beside, first + dot * 5 + 12, 40, 2 * Dot)];
  line.boxType = NSBoxCustom, line.borderWidth = 0, line.fillColor = color(Ember);
  [board addSubview:line];
  status = [Words say:[self doing] at:NSMakePoint(beside, first + dot * 5 + 32) width:room dot:Dot ink:Dim];
  [board addSubview:status];
  down += face + 14;

  struct { __unsafe_unretained NSString *title, *art, *what; bool can; } deeds[] = {
      {state == Sleeping && !hidden ? @"Wake Up" : @"Call", Paw, @"call", true},
      {@"Throw Frisbee", Frisbee, @"throw", true},
      {@"Send to Bed", Moon, @"bed", state != Sleeping},
      {hidden ? @"Show" : @"Hide", Eye, hidden ? @"call" : @"hide", true},
  };
  for (int i = 0; i < 4; i++) {
    Key *deed = key(deeds[i].title, NSMakeRect(Edge + i % 2 * (half + Gap), down, half, 36), @selector(command:));
    deed.art = deeds[i].art, deed.what = deeds[i].what, deed.enabled = deeds[i].can;
    if (i % 2) down += 36 + Gap;
  }

  head(@"Visits", Visits[visits()].about);
  double words = 0, at = Edge;
  for (int i = 0; i < Choices; i++) words += spell(Visits[i].name, NSZeroPoint, Dot, nil);
  double spare = floor((inside - words - (Choices - 1) * 4) / Choices);
  for (int i = 0; i < Choices; i++) { // the longer ones are wider
    double wide = i == Choices - 1 ? Edge + inside - at : spell(Visits[i].name, NSZeroPoint, Dot, nil) + spare;
    Key *each = key(Visits[i].name, NSMakeRect(at, down, wide, 30), @selector(visits:));
    each.tag = i, each.state = i == visits();
    each.accessibilityHelp = Visits[i].about;
    at += wide + 4;
  }
  down += 30 + 12;

  Key *along = key(@"Keeps you company", NSMakeRect(Edge, down, inside, 34), @selector(alone:));
  along.switches = YES, along.about = @"Works, watches and listens along";
  along.accessibilityHelp = along.about;
  along.state = ![NSUserDefaults.standardUserDefaults boolForKey:@"alone"];
  down += 34 + 4;
  if (!self.agent) {
    Key *login = key(@"Open at login", NSMakeRect(Edge, down, inside, 28), @selector(login:));
    login.switches = YES, login.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
    down += 28 + 4;
  }

  NSArray<Pet *> *pets = allPets();
  if (pets.count > 1) {
    head(@"Your pets", @"");
    const double wide = (inside - 2 * Gap) / 3, high = 72;
    const int lines = ((int)pets.count + 2) / 3;
    Board *all = [[Board alloc] initWithFrame:NSMakeRect(0, 0, inside, lines * (high + Gap) - Gap)];
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(Edge, down, inside, (lines > 2 ? 1.5 : lines) * (high + Gap) - Gap)];
    for (int i = 0; i < (int)pets.count; i++) {
      Key *each = [Key key:pets[i]->name in:NSMakeRect(i % 3 * (wide + Gap), i / 3 * (high + Gap), wide, high) for:self does:@selector(choose:)];
      each.face = pets[i], each.what = pets[i]->name, each.state = [pets[i]->name isEqual:pet->name];
      [all addSubview:each];
    }
    all.bare = YES;
    scroll.drawsBackground = NO;
    scroll.documentView = all;
    [board addSubview:scroll];
    down += NSHeight(scroll.frame) + Gap;
  } else down += 4;
  if (isYours(pet)) {
    key(say(@"Move %@ to the Trash", pet->name), NSMakeRect(Edge, down, inside, 30), @selector(removePet:));
    down += 30 + Gap;
  }
  key(@"Add a Pet…", NSMakeRect(Edge, down, half, 30), @selector(addPet:));
  key(@"Quit", NSMakeRect(Edge + half + Gap, down, half, 30), @selector(quit:));
  down += 30 + 6;

  head(@"Shortcuts", @"");
  void (^hint)(NSArray *, NSString *) = ^(NSArray *keys, NSString *does) {
    [board addSubview:[Hint keys:keys does:does in:NSMakeRect(Edge, down, inside, 20)]];
    down += 24;
  };
  for (int i = 0; i < Keys; i++) {
    NSString *letter = Shortcuts[i].key == kVK_ANSI_C ? @"C" : @"D";
    if (works[i]) hint(Shortcuts[i].with & shiftKey ? @[@"Option", @"Shift", letter] : @[@"Option", letter], Shortcuts[i].does);
  }
  hint(@[@"Click"], @"Pet or wake up");
  hint(@[@"Drag"], @"Move");
  hint(@[@"Right click"], @"This menu");
  down += Edge - 4;

  NSRect frame = self.sheet.frame; // its top stays where it is
  board.frame = NSMakeRect(0, 0, Wide, down);
  [self.sheet setFrame:NSMakeRect(NSMinX(frame), NSMaxY(frame) - down, Wide, down) display:NO];
  self.sheet.contentView = board;
  [self.sheet makeFirstResponder:nil];
  for (NSView *each in board.subviews)
    if ([each isKindOfClass:Key.class] && [((Key *)each).title isEqual:chosen]) [self.sheet makeFirstResponder:each];
  [self.sheet invalidateShadow];
}
- (void)quit:(id)sender { [NSApp terminate:nil]; }

- (void)close { [self.sheet orderOut:nil], [refresh invalidate], refresh = nil; }

// Opens his menu with its top in the middle here, or below it if that's not in view. The click that opens it may have just
// closed it: then it stays away.
- (void)open:(NSPoint)at {
  NSPoint pointer = NSEvent.mouseLocation;
  if (self.sheet.visible) return [self close];
  if (CACurrentMediaTime() - since < 1 && hypot(pointer.x - left.x, pointer.y - left.y) < 4) return (void)(since = 0);
  if (!self.sheet) {
    self.sheet = [[Sheet alloc] initWithContentRect:NSZeroRect styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                            backing:NSBackingStoreBuffered defer:NO];
    self.sheet.opaque = self.sheet.hidesOnDeactivate = NO;
    self.sheet.hasShadow = YES;
    self.sheet.backgroundColor = NSColor.clearColor;
    self.sheet.level = NSPopUpMenuWindowLevel;
    self.sheet.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
    self.sheet.title = @"Bonnie";
    // A click anywhere else closes it.
    const NSEventMask clicks = NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown;
    void (^elsewhere)(void) = ^{
      if (!self.sheet.visible) return;
      self->left = NSEvent.mouseLocation, self->since = CACurrentMediaTime();
      [self close];
    };
    [NSEvent addGlobalMonitorForEventsMatchingMask:clicks handler:^(NSEvent *event) { elsewhere(); }];
    [NSEvent addLocalMonitorForEventsMatchingMask:clicks handler:^(NSEvent *event) {
      if (event.window != self.sheet) elsewhere();
      return event;
    }];
  }
  shown = nil, [self fill], [self live];
  NSRect view = NSScreen.screens.firstObject.frame;
  for (NSScreen *each in NSScreen.screens)
    if (NSMouseInRect(at, each.frame, NO)) view = each.frame;
  NSSize size = self.sheet.frame.size;
  double x = MIN(MAX(at.x - size.width / 2, NSMinX(view) + 8), NSMaxX(view) - size.width - 8);
  [self.sheet setFrameOrigin:NSMakePoint(round(x), round(MAX(at.y - size.height, NSMinY(view) + 8)))];
  [self.sheet makeKeyAndOrderFront:nil];
  refresh = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *timer) { self.sheet.visible ? [self live] : [self close]; }];
  [NSRunLoop.mainRunLoop addTimer:refresh forMode:NSRunLoopCommonModes];
}
- (void)paw:(NSStatusBarButton *)sender {
  NSRect button = [sender.window convertRectToScreen:[sender convertRect:sender.bounds toView:nil]];
  [self open:NSMakePoint(NSMidX(button), NSMinY(button) - 4)];
}

// From another program, at the pointer.
- (void)received:(NSNotification *)note {
  if ([note.object hasPrefix:@"site "]) return (void)(site = [[note.object substringFromIndex:5] intValue]);
  if (![note.object isEqual:@"menu"]) return command(note.object);
  NSPoint at = NSEvent.mouseLocation;
  for (NSScreen *screen in NSScreen.screens)
    if (NSMouseInRect(at, screen.frame, NO)) at.y = MIN(at.y, NSMaxY(screen.frame) - Bar);
  [self open:at];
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
  if (state != Sleeping) sent = false;
  settled = state == Sleeping || state == Joining ? state : Away;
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
- (void)rightMouseDown:(NSEvent *)event { [app open:NSEvent.mouseLocation]; }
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
    if ([option isEqual:@"title"]) { // only what it's for gets sent, as others could read along
      NSString *title = [[NSString alloc] initWithData:[NSFileHandle.fileHandleWithStandardInput readDataToEndOfFile] encoding:NSUTF8StringEncoding];
      [others postNotificationName:Commands object:say(@"site %d", purpose(title ?: @"")) userInfo:nil deliverImmediately:YES];
      return 0;
    }
    if ([@[@"check", @"add"] containsObject:option]) {
      NSString *problem = @"Say which file.";
      Pet *given = argc > 2 ? load([NSURL fileURLWithPath:@(argv[2])], &problem) : nil;
      if (given && [option isEqual:@"add"]) {
        problem = keep(given, [NSString stringWithContentsOfFile:@(argv[2]) encoding:NSUTF8StringEncoding error:nil]);
        if (!problem) [others postNotificationName:Commands object:say(@"pet %@", given->name) userInfo:nil deliverImmediately:YES];
      } else if (given && argc > 3 && !sheet(given, @(argv[3]))) problem = @"The picture couldn't be saved.";
      if (given) printf("%s", given->notes.UTF8String);
      if (problem) return fprintf(stderr, "%s\n", problem.UTF8String), 1;
      return printf("%s is %s.\n", given->name.UTF8String, [option isEqual:@"add"] ? "here" : "fine"), 0;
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
    discs[0] = image(Disc1, props()), discs[1] = image(Disc2, props());

    panel = window(NSMakeSize(Width + 2 * Side, Height + Above));
    parachute = layer(panel, NSMakeSize(26 * Scale, 22 * Scale), image(Parachute, props()));
    parachute.anchorPoint = CGPointMake(0.5, 0);
    parachute.hidden = YES;
    toy = layer(panel, Disc, discs[0]); // behind his snout
    toy.hidden = YES;
    dog = layer(panel, NSMakeSize(Width, Height), NULL);
    dog.position = CGPointMake(Side + Width / 2, Height / 2);
    heart = layer(panel, NSMakeSize(7 * 2, 6 * 2), image(Heart, props()));
    heart.opacity = 0;
    woof = layer(panel, NSZeroSize, NULL);
    woof.anchorPoint = CGPointMake(0.5, 0);
    woof.hidden = YES;
    for (int i = 0; i < 2; i++) notes[i] = layer(panel, NSMakeSize(8 * 2, 5 * 2), image(Note, props())), notes[i].hidden = YES;
    for (int i = 0; i < 3; i++) snores[i] = layer(panel, NSZeroSize, image(Snore, props())), snores[i].hidden = YES;
    wear(current());
    furniture = window(NSMakeSize(1, 1));
    scene = layer(furniture, NSZeroSize, NULL);
    NSString *const drawn[2][3] = {{Desk1, Desk2, Desk3}, {Set1, Set2, Set3}};
    for (int i = 0; i < 6; i++) scenes[i / 3][i % 3] = image(drawn[i / 3][i % 3], props());
    flying = window(Disc);
    disc = layer(flying, Disc, discs[0]);

    app = [App new];
    app.agent = agent;
    app.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    app.item.button.image = [NSImage imageWithSystemSymbolName:@"pawprint.fill" accessibilityDescription:@"Bonnie"];
    app.item.button.target = app;
    app.item.button.action = @selector(paw:);
    [app.item.button sendActionOn:NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown];
    NSApp.delegate = app;
    [others addObserver:app selector:@selector(received:) name:Commands object:nil
        suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];

    NSNotificationCenter *center = NSWorkspace.sharedWorkspace.notificationCenter;
    app.before = NSWorkspace.sharedWorkspace.frontmostApplication;
    [center addObserver:app selector:@selector(activated:) name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [center addObserverForName:NSWorkspaceScreensDidSleepNotification object:nil queue:nil
                    usingBlock:^(NSNotification *note) { asleep = true, update(); }];
    [center addObserverForName:NSWorkspaceScreensDidWakeNotification object:nil queue:nil
                    usingBlock:^(NSNotification *note) { asleep = false, update(); }];
    // His screen may be gone, so he starts over.
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidChangeScreenParametersNotification object:nil queue:nil
                                                usingBlock:^(NSNotification *note) {
                                                  [app close], held = false, bed = NAN, gone(), update();
                                                }];
    [NSTimer scheduledTimerWithTimeInterval:4 repeats:YES block:^(NSTimer *timer) { look(); }].tolerance = 1;
    takeKeys(agent);
    if (isinf(gap())) until = INFINITY; // otherwise he comes to say hello
    update();
    [NSApp run];
  }
}
