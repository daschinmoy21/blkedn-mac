// Flips macOS between dark and light. AppleScript could too, but Rift's app isn't allowed to control other
// apps, so macOS would block it. This is the call System Settings' own switch ends up in; it needs no permission.
#include <dlfcn.h>
#include <stdbool.h>
#include <stdio.h>

int main(void) {
  void *skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
  bool (*isDark)(void) = skylight ? dlsym(skylight, "SLSGetAppearanceThemeLegacy") : NULL;
  void (*setDark)(bool) = skylight ? dlsym(skylight, "SLSSetAppearanceThemeLegacy") : NULL;
  if (!isDark || !setDark) {
    fputs("flip: this macOS version no longer has the dark mode call\n", stderr);
    return 1;
  }
  setDark(!isDark());
  return 0;
}
