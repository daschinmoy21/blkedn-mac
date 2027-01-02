// The pets there are: the ones that come with the app, and your own in ~/Library/Application Support/Bonnie.
#import "pet.h"

static NSURL *folder(void) {
  NSURL *support = [NSFileManager.defaultManager URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:nil];
  return [support URLByAppendingPathComponent:@"Bonnie" isDirectory:YES];
}

static NSURL *fileFor(Pet *pet) { return [folder() URLByAppendingPathComponent:say(@"%@.pet", pet->name)]; }
static bool isYours(Pet *pet) { return [NSFileManager.defaultManager fileExistsAtPath:fileFor(pet).path]; }

static Pet *load(NSURL *file, NSString **problem) {
  NSData *data = [NSData dataWithContentsOfURL:file options:0 error:nil];
  NSString *text = data.length && data.length < 1 << 20 ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
  if (text) return parse(text, problem);
  if (problem) *problem = @"That file can't be read.";
  return nil;
}

// By name. Yours win over the ones that come with the app.
static NSArray<Pet *> *allPets(void) {
  NSMutableDictionary<NSString *, Pet *> *found = [NSMutableDictionary new];
  NSArray *places = @[[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"Pets"], folder()];
  for (NSURL *place in places)
    for (NSURL *file in [NSFileManager.defaultManager contentsOfDirectoryAtURL:place includingPropertiesForKeys:nil options:0 error:nil]) {
      Pet *pet = [file.pathExtension isEqual:@"pet"] ? load(file, NULL) : nil;
      if (pet) found[pet->name] = pet;
    }
  return [found.allValues sortedArrayUsingComparator:^(Pet *a, Pet *b) { return [a->name localizedStandardCompare:b->name]; }];
}

// Keeps a pet. An older one with that name goes to the Trash.
static NSString *keep(Pet *pet, NSString *text) {
  NSError *error;
  NSFileManager *files = NSFileManager.defaultManager;
  NSURL *file = fileFor(pet);
  if (![files createDirectoryAtURL:folder() withIntermediateDirectories:YES attributes:nil error:&error] ||
      (isYours(pet) && ![files trashItemAtURL:file resultingItemURL:nil error:&error]) ||
      ![text writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&error])
    return error.localizedDescription;
  return nil;
}

static NSImage *enlarged(CGImageRef small, double scale) {
  id kept = (__bridge id)small;
  return [NSImage imageWithSize:NSMakeSize(CGImageGetWidth(small) * scale, CGImageGetHeight(small) * scale) flipped:NO
                 drawingHandler:^(NSRect all) {
                   NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationNone;
                   CGContextDrawImage(NSGraphicsContext.currentContext.CGContext, all, (__bridge CGImageRef)kept);
                   return YES;
                 }];
}

// Every picture on one sheet, for whoever drew them to check.
static bool sheet(Pet *pet, NSString *path) {
  const int across = 5, wide = Columns * 8 + 16, high = Rows * 8 + 34, down = (Frames + 1 + across - 1) / across;
  NSBitmapImageRep *all = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:across * wide pixelsHigh:down * high bitsPerSample:8 samplesPerPixel:4
                                                                    hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
  NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:all];
  [[NSColor colorWithWhite:0.8 alpha:1] set];
  NSRectFill(NSMakeRect(0, 0, across * wide, down * high));
  for (int i = 0; i <= Frames; i++) {
    double left = i % across * wide + 8, bottom = (down - 1 - i / across) * high + 26;
    CGImageRef drawn = i < Frames ? picture(pet, i, false) : bubble(pet);
    NSImage *big = enlarged(drawn, i < Frames ? 8 : 4);
    [[NSColor colorWithWhite:0.9 alpha:1] set];
    NSRectFill(NSMakeRect(left, bottom, Columns * 8, Rows * 8));
    if (i <= Twitching && pet->drawn[i]) { // with the frisbee, behind the snout
      CGImageRef disc = image(Disc1, props());
      [enlarged(disc, 8) drawInRect:NSMakeRect(left + (pet->mouths[i].x - 6.5) * 8, bottom + (Rows - pet->mouths[i].y - 2.5) * 8, 13 * 8, 5 * 8)
                           fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:0.45];
      CGImageRelease(disc);
    }
    [big drawInRect:(NSRect){{left, bottom}, big.size}];
    NSString *title = i == Frames ? @"what it says" : pet->drawn[i] ? @(names[i]) : say(@"%s: not drawn", names[i]);
    [title drawAtPoint:NSMakePoint(left, bottom - 20) withAttributes:@{NSFontAttributeName : [NSFont systemFontOfSize:13]}];
    CGImageRelease(drawn);
  }
  [NSGraphicsContext.currentContext flushGraphics];
  return [[all representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES];
}
