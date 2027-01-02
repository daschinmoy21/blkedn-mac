// What you're doing, as far as macOS tells without asking you for a permission: whether music plays, which app is in
// front and what kind it says it is, and whether it shows a video.
#import <Cocoa/Cocoa.h>
#import <CoreAudio/CoreAudio.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <libproc.h>

enum { Nothing, Work, Film, Songs };
static int site; // what the page in the browser is for, if someone told (see `Bonnie title`)

// The app a process belongs to. Helpers are inside their app, so the outermost one counts.
static NSBundle *appOf(pid_t process) {
  char path[PROC_PIDPATHINFO_MAXSIZE] = "";
  proc_pidpath(process, path, sizeof path);
  char *end = strstr(path, ".app/");
  if (!end) return nil;
  end[4] = 0;
  return [NSBundle bundleWithPath:@(path)];
}

// Safari and other apps leave their pages to this.
static bool isWebKit(pid_t process) {
  char path[PROC_PIDPATHINFO_MAXSIZE] = "";
  proc_pidpath(process, path, sizeof path);
  return strstr(path, "com.apple.WebKit");
}

static bool is(NSBundle *app, NSString *kinds) { // as in the App Store
  NSString *kind = [app objectForInfoDictionaryKey:@"LSApplicationCategoryType"];
  return [kind hasPrefix:@"public.app-category."] && [[kinds componentsSeparatedByString:@" "] containsObject:[kind substringFromIndex:20]];
}

static bool isBrowser(NSBundle *app) {
  if (!app.bundleIdentifier || is(app, @"developer-tools")) return false; // some of those open links as well
  for (NSURL *each in [NSWorkspace.sharedWorkspace URLsForApplicationsToOpenURL:[NSURL URLWithString:@"https://example.com"]])
    if ([[NSBundle bundleWithURL:each].bundleIdentifier isEqual:app.bundleIdentifier]) return true;
  return false;
}

static UInt32 number(AudioObjectID object, AudioObjectPropertySelector selector) {
  AudioObjectPropertyAddress address = {selector, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
  UInt32 value = 0, size = sizeof value;
  return AudioObjectGetPropertyData(object, &address, 0, NULL, &size, &value) ? 0 : value;
}

// Goes through the programs that have to do with sound.
static bool anySound(bool (^matches)(pid_t process, bool plays, bool records)) {
  AudioObjectPropertyAddress address = {kAudioHardwarePropertyProcessObjectList, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
  AudioObjectID all[512];
  UInt32 size = sizeof all;
  if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, 0, NULL, &size, all)) return false;
  for (UInt32 i = 0; i < size / sizeof *all; i++)
    if (number(all[i], kAudioProcessPropertyIsRunning) &&
        matches((pid_t)number(all[i], kAudioProcessPropertyPID), number(all[i], kAudioProcessPropertyIsRunningOutput), number(all[i], kAudioProcessPropertyIsRunningInput)))
      return true;
  return false;
}

static bool musicPlays(void) {
  return anySound(^bool(pid_t process, bool plays, bool records) {
    if (!plays || records) return false; // equalizers and calls listen as well, players don't
    NSBundle *app = appOf(process);
    return is(app, @"music") || [@[@"com.apple.Music", @"com.spotify.client"] containsObject:app.bundleIdentifier ?: @""] || isBrowser(app) || isWebKit(process);
  });
}

static bool inCall(NSBundle *app) {
  return anySound(^bool(pid_t process, bool plays, bool records) { return records && [appOf(process).bundlePath isEqual:app.bundlePath]; });
}

// Apps keep the screen on while they show a video.
static bool showsVideo(NSBundle *app) {
  CFDictionaryRef all = NULL;
  if (IOPMCopyAssertionsByProcess(&all) || !all) return false;
  NSDictionary<NSNumber *, NSArray<NSDictionary *> *> *awake = CFBridgingRelease(all);
  for (NSNumber *process in awake)
    for (NSDictionary *each in awake[process])
      if ([@[@"NoDisplaySleepAssertion", @"PreventUserIdleDisplaySleep"] containsObject:each[@"AssertType"] ?: @""] &&
          ([appOf(process.intValue).bundlePath isEqual:app.bundlePath] || isWebKit(process.intValue)))
        return true;
  return false;
}

static int activity(void) {
  NSURL *front = NSWorkspace.sharedWorkspace.frontmostApplication.bundleURL;
  NSBundle *app = front ? [NSBundle bundleWithURL:front] : nil;
  if (isBrowser(app)) return inCall(app) ? Work : site == Songs ? Nothing : site ? site : showsVideo(app) ? Film : Nothing;
  if (is(app, @"video entertainment")) return showsVideo(app) ? Film : Nothing;
  if (is(app, @"developer-tools productivity business education finance graphics-design reference")) return Work;
  // These don't say what they are.
  for (NSString *each in @[@"com.apple.Terminal", @"com.apple.dt.", @"com.googlecode.iterm2", @"net.kovidgoyal.kitty", @"org.alacritty", @"com.github.wez.wezterm",
                           @"com.microsoft.", @"com.jetbrains.", @"com.adobe.", @"notion.id", @"md.obsidian", @"org.zotero.zotero", @"com.figma.Desktop", @"us.zoom.xos"])
    if ([app.bundleIdentifier hasPrefix:each]) return Work;
  return Nothing;
}

// What a page is for, by the title of the browser's window. Sites put their name at one end, set apart by a dash or so.
// Mostly the last one, so that counts first, and a name by itself counts before one that only starts a part: what the page
// is about can be a site as well, like "Netflix - Wikipedia".
static int purpose(NSString *title) {
  for (NSString *dash in @[@" – ", @" — ", @" | ", @" · ", @" • ", @": "]) title = [title stringByReplacingOccurrencesOfString:dash withString:@" - "];
  NSArray *parts = [title componentsSeparatedByString:@" - "];
  NSArray *songs = @[@"YouTube Music", @"Spotify", @"SoundCloud", @"Apple Music", @"Bandcamp"];
  NSArray *films = @[@"YouTube", @"Netflix", @"Prime Video", @"Amazon Prime", @"Disney+", @"JioHotstar", @"Hotstar", @"Twitch", @"Hulu", @"HBO Max", @"Crunchyroll", @"Apple TV", @"Plex",
              @"Vimeo", @"SonyLIV", @"ZEE5", @"MUBI"];
  NSArray *works = @[@"Google Docs", @"Google Sheets", @"Google Slides", @"Google Forms", @"Google Drive", @"Google Classroom", @"Google Scholar", @"Google Calendar", @"Gmail", @"Colab",
              @"Microsoft Excel", @"Microsoft Word", @"Microsoft PowerPoint", @"Microsoft 365", @"Microsoft Teams", @"OneNote", @"Excel", @"Outlook", @"SharePoint", @"Notion", @"Overleaf",
              @"Canvas", @"Moodle", @"Blackboard", @"Coursera", @"edX", @"Udemy", @"Khan Academy", @"Quizlet", @"Grammarly", @"arXiv", @"JSTOR", @"Wikipedia", @"GitHub", @"GitLab",
              @"Stack Overflow", @"LeetCode", @"Jupyter", @"Replit", @"MDN", @"localhost", @"Figma", @"Canva", @"Jira", @"Confluence", @"Linear", @"Trello", @"Slack", @"ChatGPT", @"Claude"];
  for (int whole = 1; whole >= 0; whole--)
    for (NSString *part in parts.reverseObjectEnumerator) {
      bool (^names)(NSArray *) = ^bool(NSArray *sites) {
        if (whole) return [sites containsObject:part];
        for (NSString *each in sites)
          if ([part hasPrefix:each] && (part.length == each.length || ![NSCharacterSet.letterCharacterSet characterIsMember:[part characterAtIndex:each.length]])) return true;
        return false;
      };
      if (names(songs)) return Songs; // before YouTube
      if (names(films)) return Film;
      if (names(works)) return Work;
    }
  for (NSString *part in parts) // a document that's open in the browser
    if ([@[@"pdf", @"docx", @"xlsx", @"pptx", @"ipynb"] containsObject:part.pathExtension.lowercaseString]) return Work;
  return Nothing;
}
