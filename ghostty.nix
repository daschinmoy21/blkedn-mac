# Ghostty's look on the Mac: see-through with a soft blur and no title bar.
# The app itself comes from Homebrew. blkedn leaves Ghostty's config to Noctalia, so there's nothing to import.
# Anything set in ~/Library/Application Support/com.mitchellh.ghostty/config.ghostty wins over this.
{
  programs.ghostty = {
    enable = true;
    package = null;
    settings = {
      background-opacity = 0.7;
      background-blur = 13;
      # With no title bar to grab, move windows with Rift (Option+Shift+H/J/K/L).
      macos-titlebar-style = "hidden";
      window-padding-x = 14;
      window-padding-y = 10;
      resize-overlay = "never"; # Rift resizes windows all the time
      quick-terminal-size = "50%"; # the drop-down (Option+Shift+Return, see rift.nix)
    };
  };
}
