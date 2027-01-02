// A pet is a text file: a name, colors, and pictures drawn with letters. Bonnie's is ../pets/Bonnie.pet, and
// ../.claude/skills/add-a-pet/SKILL.md explains how to make one.
#import <Cocoa/Cocoa.h>

#import "art.h"

static const int Columns = 26, Rows = 19, Scale = 3;

enum { Walking1, Walking2, Running1, Running2, Sitting1, Sitting2, Twitching, Napping1, Napping2, Sniffing1, Sniffing2, Bowing1, Bowing2, Music1, Music2, Frames };
static const char *const names[Frames] = {"walk1", "walk2", "run1", "run2", "sit1", "sit2", "sit3", "nap1", "nap2", "sniff1", "sniff2", "bow1", "bow2", "music1", "music2"};
// What stands in for a picture that isn't there. The ones without have to be.
static const int instead[Frames] = {-1, Walking1, Walking1, Walking2, -1, Sitting1, Sitting1, -1, Napping1, Walking1, Walking2, Sitting1, Sitting2, Sitting1, Sitting2};

static const uint32_t Clear = UINT32_MAX;
typedef uint32_t Colors[128];

@interface Pet : NSObject {
@public
  NSString *name, *says;
  NSString *art[Frames]; // rows of letters, all the same size
  bool drawn[Frames];     // or another one stands in
  NSPoint mouths[Frames]; // column and row
  NSMutableString *notes; // what may be a mistake
  int top, low;           // the row of the highest thing on it when it sits or stands, and when it sleeps
  Colors colors;
  char shut[128]; // what each letter is when the eyes are closed
}
@end
@implementation Pet
@end

static NSString *say(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static NSString *say(NSString *format, ...) {
  va_list arguments;
  va_start(arguments, format);
  NSString *result = [[NSString alloc] initWithFormat:format arguments:arguments];
  va_end(arguments);
  return result;
}

// Fills a picture up to the full size, standing on the ground. Returns what's wrong with it, if anything.
static NSString *finish(Pet *pet, int frame, NSArray<NSString *> *rows) {
  if ((int)rows.count > Rows) return say(@"%s has %d rows. The most is %d.", names[frame], (int)rows.count, Rows);
  NSUInteger longest = 0;
  for (NSString *each in rows) longest = MAX(longest, each.length);
  for (NSUInteger i = 0; i < rows.count; i++)
    if (rows[i].length < longest) [pet->notes appendFormat:@"%s, row %d has %d letters, and another row has %d.\n", names[frame], (int)i + 1, (int)rows[i].length, (int)longest];
  NSMutableArray *full = [NSMutableArray new];
  NSString *empty = [@"" stringByPaddingToLength:Columns withString:@"." startingAtIndex:0];
  for (int i = (int)rows.count; i < Rows; i++) [full addObject:empty];
  for (NSString *each in rows) {
    NSString *row = [each stringByReplacingOccurrencesOfString:@" " withString:@"."];
    int width = (int)row.length;
    while (width && [row characterAtIndex:width - 1] == '.') width--;
    if (width > Columns) return say(@"%s, row %d is %d wide. The most is %d.", names[frame], (int)[rows indexOfObjectIdenticalTo:each] + 1, width, Columns);
    for (int i = 0; i < width; i++) {
      unichar c = [row characterAtIndex:i];
      if (c != '.' && (c > 127 || pet->colors[c] == Clear)) return say(@"%s uses \"%C\", which has no color.", names[frame], c);
    }
    [full addObject:[[row substringToIndex:width] stringByPaddingToLength:Columns withString:@"." startingAtIndex:0]];
  }
  pet->art[frame] = [full componentsJoinedByString:@"\n"];
  pet->drawn[frame] = true;
  return nil;
}

// Reads a pet. Anything before its name or after its last picture is left alone, so an AI's whole answer will do.
static Pet *parse(NSString *text, NSString **problem) {
  Pet *pet = [Pet new];
  pet->notes = [NSMutableString new];
  for (int i = 0; i < 128; i++) pet->colors[i] = Clear, pet->shut[i] = (char)i;
  pet->colors['#'] = 0x140c08;
  pet->says = @"HI!";
  for (int i = 0; i < Frames; i++) pet->mouths[i] = NSMakePoint(i >= Sitting1 && i <= Twitching ? 22 : 23.5, 9.5);

  NSMutableArray *rows = nil;
  int frame = -1;
  NSString *wrong = nil;
  NSString *lines = [[text stringByReplacingOccurrencesOfString:@"\r" withString:@""] stringByAppendingString:@"\n"];
  for (NSString *each in [lines componentsSeparatedByString:@"\n"]) {
    NSString *line = each;
    while ([line hasSuffix:@" "]) line = [line substringToIndex:line.length - 1];
    if (rows) {
      if (line.length && ![line hasPrefix:@"```"] && ![line hasPrefix:@"["]) {
        [rows addObject:line];
        continue;
      }
      if (!rows.count && !line.length) continue;
      if ((wrong = finish(pet, frame, rows))) break;
      rows = nil;
    }
    char word[32], letter, other;
    unsigned color;
    double column, row;
    const char *c = line.UTF8String;
    if ([line hasPrefix:@"name:"]) pet->name = [[line substringFromIndex:5] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    else if (!pet->name) continue;
    else if ([line hasPrefix:@"says:"]) pet->says = [[line substringFromIndex:5] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].uppercaseString;
    else if (sscanf(c, "color %c #%6x", &letter, &color) == 2 && letter > 32 && letter != '.' && letter != '[') pet->colors[(int)letter] = color;
    else if (sscanf(c, "blink %c %c", &letter, &other) == 2 && letter > 0 && other > 0) pet->shut[(int)letter] = other;
    else if (sscanf(c, "[%31[a-z0-9]", word) == 1) {
      for (frame = 0; frame < Frames && strcmp(names[frame], word); frame++) {}
      if (frame == Frames) {
        wrong = say(@"There's no picture called \"%s\".", word);
        break;
      }
      const char *mouth = strstr(c, "mouth ");
      if (mouth) {
        if (sscanf(mouth, "mouth %lf %lf", &column, &row) != 2 || column < 0 || column > Columns || row < 0 || row > Rows) {
          wrong = say(@"The mouth of %s isn't in the picture. Say its column and row, like \"mouth 23.5 9.5\".", word);
          break;
        }
        pet->mouths[frame] = NSMakePoint(column, row);
      }
      rows = [NSMutableArray new];
    }
  }
  if (!wrong && !pet->name.length) wrong = @"There's no line with the name, like \"name: Bonnie\".";
  if (!wrong && (pet->name.length > 30 || [pet->name containsString:@"/"] || [pet->name hasPrefix:@"."])) wrong = @"That name won't do. Use up to 30 letters, without a slash.";
  if (!wrong && pet->says.length > 8) wrong = @"What it says can have 8 letters at most.";
  for (NSUInteger i = 0; !wrong && i < pet->says.length; i++)
    if (!letters()[[pet->says substringWithRange:NSMakeRange(i, 1)]]) wrong = @"What it says can only have the letters A to Z, spaces, ! and ?.";
  for (int i = 0; !wrong && i < 128; i++)
    if (pet->shut[i] != '.' && pet->shut[i] != i && pet->colors[(int)pet->shut[i]] == Clear) wrong = say(@"blink uses \"%c\", which has no color.", pet->shut[i]);
  for (int i = 0; !wrong && i < Frames; i++)
    if (!pet->art[i] && instead[i] < 0) wrong = say(@"The picture %s is missing.", names[i]);
  for (int pass = 0; !wrong && pass < 2; pass++) // what stands in may need one itself
    for (int i = 0; i < Frames; i++)
      if (!pet->art[i] && pet->art[instead[i]]) pet->art[i] = pet->art[instead[i]], pet->mouths[i] = pet->mouths[instead[i]];
  if (!wrong) {
    NSUInteger (^first)(int) = ^(int i) { return [pet->art[i] rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@".\n"] invertedSet]].location; };
    for (int i = 0; i < Frames && !wrong; i++)
      if (first(i) == NSNotFound) wrong = say(@"The picture %s is empty.", names[i]);
    pet->top = (int)(MIN(first(Sitting1), first(Walking1)) / (Columns + 1)), pet->low = (int)(first(Napping1) / (Columns + 1));
  }
  if (problem) *problem = wrong;
  return wrong ? nil : pet;
}

static CGImageRef image(NSString *art, const Colors colors) CF_RETURNS_RETAINED;
static CGImageRef image(NSString *art, const Colors colors) {
  NSArray<NSString *> *rows = [art componentsSeparatedByString:@"\n"];
  int width = (int)rows[0].length, height = (int)rows.count;
  CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, 0, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  for (int y = 0; y < height; y++)
    for (int x = 0; x < width; x++) {
      unichar c = [rows[y] characterAtIndex:x];
      if (c == '.') continue;
      uint32_t color = colors[c & 127];
      CGContextSetRGBFillColor(context, (color >> 16) / 255.0, (color >> 8 & 255) / 255.0, (color & 255) / 255.0, 1);
      CGContextFillRect(context, CGRectMake(x, height - 1 - y, 1, 1));
    }
  CGImageRef result = CGBitmapContextCreateImage(context);
  CGContextRelease(context), CGColorSpaceRelease(space);
  return result;
}

static CGImageRef picture(Pet *pet, int frame, bool eyesShut) CF_RETURNS_RETAINED;
static CGImageRef picture(Pet *pet, int frame, bool eyesShut) {
  NSMutableString *art = [pet->art[frame] mutableCopy];
  for (NSUInteger i = 0; eyesShut && i < art.length; i++) {
    unichar c = [art characterAtIndex:i];
    if (c < 128 && pet->shut[c] != c) [art replaceCharactersInRange:NSMakeRange(i, 1) withString:say(@"%c", pet->shut[c])];
  }
  return image(art, pet->colors);
}

// The colors of the heart, the frisbee and so on.
static const uint32_t *props(void) {
  static Colors colors;
  colors['#'] = 0x140c08, colors['w'] = 0xf6f0e6, colors['f'] = 0xff5a3c, colors['h'] = 0xff4d6d, colors['s'] = 0xa9adb3;
  colors['k'] = 0x1c2230, colors['g'] = 0x6fcf7c, colors['b'] = 0x6db3f2, colors['y'] = 0xffd166, colors['o'] = 0xc08a55, colors['d'] = 0x8a5a36;
  return colors;
}

// A speech bubble with what it says.
static CGImageRef bubble(Pet *pet) CF_RETURNS_RETAINED;
static CGImageRef bubble(Pet *pet) {
  NSMutableArray *rows = [NSMutableArray arrayWithObjects:@"", @"", @"", @"", @"", nil];
  for (NSUInteger i = 0; i < pet->says.length; i++) {
    NSArray *letter = [letters()[[pet->says substringWithRange:NSMakeRange(i, 1)]] componentsSeparatedByString:@" "];
    for (int r = 0; r < 5; r++) rows[r] = say(@"%@%@%@", rows[r], i ? @"w" : @"", [letter[r] stringByReplacingOccurrencesOfString:@"." withString:@"w"]);
  }
  int inside = MAX((int)[rows[0] length] + 2, 8);
  NSString *(^line)(NSString *, NSString *, NSString *) = ^(NSString *end, NSString *start, NSString *fill) {
    return say(@"%@%@%@", end, [start stringByPaddingToLength:inside withString:fill startingAtIndex:0], end);
  };
  NSMutableArray *art = [NSMutableArray arrayWithObjects:line(@".", @"", @"#"), line(@"#", @"", @"w"), nil];
  for (NSString *row in rows) [art addObject:line(@"#", [@"w" stringByAppendingString:row], @"w")];
  [art addObjectsFromArray:@[line(@"#", @"", @"w"), line(@".", @"##www", @"#"), line(@".", @"...#w#", @"."), line(@".", @"....#", @".")]];
  return image([art componentsJoinedByString:@"\n"], props());
}
