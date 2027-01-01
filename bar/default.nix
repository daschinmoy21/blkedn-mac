# Top bar for the Mac (SketchyBar), black or white with macOS's appearance. In dark mode it's as black and
# as tall as the notch, so the notch disappears into it.
#
#   [1] 2 3 | ▯▯▮▯ window title   (notch)   song  ·  artist   cpu  memory  network  volume  wifi  battery  date  time
#
# The strip in the middle of the left side is the workspace in miniature: one cell per Rift column, as wide
# as the column. Filled cells are on screen, the rest are scrolled out of view, and the focused one is lit up.
# Clicking a workspace or a cell goes there. It sits where the macOS menu bar was, which is set to hide below
# (move the pointer to the top edge to see it). Rift keeps its windows clear of the notch, so also of the bar.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  sonora = "/Applications/Sonora.app/Contents/MacOS/sonora";
  script = name: runtimeInputs:
    pkgs.writeShellApplication {
      name = "bar-${name}";
      # rift-cli comes from Homebrew, like Rift itself.
      runtimeInputs = [pkgs.sketchybar] ++ runtimeInputs;
      excludeShellChecks = ["SC1090" "SC1091" "SC2034"]; # files it can't follow, and what comes from them
      text = ''
        export PATH="$PATH:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        ICON_MAP=${pkgs.sketchybar-app-font}/bin/icon_map.sh # app name to icon
        SONORA=''${SONORA:-${sonora}}
        JQ=${./jq}
        BONNIE=${bonnie}
        . ${./colors.sh}
        ${builtins.readFile (./. + "/${name}.sh")}
      '';
    };
  bonnie = lib.getExe inputs.bonnie.packages.${pkgs.stdenv.hostPlatform.system}.default;
  rift = script "rift" [pkgs.jq];
  status = script "status" [pkgs.jq tools];

  tools = pkgs.runCommandCC "bar-tools" {} ''
    mkdir -p $out/bin
    $CC -O2 -Wall -Werror -framework CoreAudio -framework CoreFoundation ${./sensors.c} -o $out/bin/sensors
    $CC -O2 -Wall -Werror -framework ApplicationServices ${./menu.c} -o $out/bin/menu
  '';

  # Keeps the readings up to date.
  stats-watch = pkgs.writeShellApplication {
    name = "bar-stats-watch";
    runtimeInputs = [pkgs.sketchybar tools];
    text = ''
      sensors stats | while read -r cpu memory down up; do
        sketchybar --set cpu label="$cpu" --set memory label="$memory" \
          --set download label="$down" --set upload label="$up" || true
      done
    '';
  };

  # Sonora prints a line whenever the song, or playing and paused, changes. Each one updates the bar.
  song-watch = pkgs.writeShellApplication {
    name = "bar-song-watch";
    runtimeInputs = [pkgs.sketchybar];
    text = ''
      while :; do
        ${sonora} watch 2>/dev/null | while read -r _; do sketchybar --trigger song || true; done || true
        sketchybar --trigger song || true # Sonora quit
        sleep 5
      done
    '';
  };

  # The helper behind the pop-ups. It lives outside the Nix store and is only replaced when its source changes,
  # because macOS forgets its Accessibility permission whenever the app is a different build.
  menus = {
    app = "${config.home.homeDirectory}/Applications/TopBar.app";
    source = builtins.hashFile "sha256" ./menus.m;
    bin = pkgs.runCommandCC "top-bar" {} ''
      mkdir $out
      $CC -fobjc-arc -O2 -Wall -Werror -framework Cocoa ${./menus.m} -o $out/top-bar
    '';
    plist = pkgs.writeText "Info.plist" (lib.generators.toPlist {escape = true;} {
      CFBundleExecutable = "top-bar";
      CFBundleIdentifier = "local.top-bar";
      CFBundleName = "TopBar";
      CFBundlePackageType = "APPL";
      CFBundleShortVersionString = "1.0";
      LSUIElement = true;
    });
  };
in {
  home.activation.topBar = lib.hm.dag.entryBetween ["setupLaunchAgents"] ["writeBoundary"] ''
    app=${menus.app}
    if [ "$(cat "$app/Contents/Resources/source" 2>/dev/null)" != ${menus.source} ]; then
      run rm -rf "$app"
      run mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
      run install -m 755 ${menus.bin}/top-bar "$app/Contents/MacOS/top-bar"
      run install -m 644 ${menus.plist} "$app/Contents/Info.plist"
      run install -m 644 ${pkgs.writeText "source" menus.source} "$app/Contents/Resources/source"
      run /usr/bin/codesign --force --sign - "$app"
    fi
  '';

  # App icons and the symbols for battery, wifi and volume.
  home.packages = [
    pkgs.sketchybar-app-font
    pkgs.nerd-fonts.symbols-only
  ];

  # System Settings > Menu Bar > Automatically hide and show the menu bar: Always.
  targets.darwin.defaults.NSGlobalDomain._HIHideMenuBar = true;
  # System Settings > Menu Bar > Sound: always. The volume icon can only open what's in the (hidden) menu bar.
  targets.darwin.currentHostDefaults."com.apple.controlcenter".Sound = 18;

  # A switch reloads the running bar.
  xdg.configFile."sketchybar/sketchybarrc".onChange = "${pkgs.sketchybar}/bin/sketchybar --reload || true";

  launchd.agents =
    lib.mapAttrs (_: program: {
      enable = true;
      config = {
        ProgramArguments = [(lib.getExe program)];
        RunAtLoad = true;
        KeepAlive = true;
        LimitLoadToSessionType = "Aqua";
      };
    }) {
      bar-song = song-watch;
      bar-stats = stats-watch;
    }
    // {
      top-bar = {
        enable = true;
        config = rec {
          ProgramArguments = ["${menus.app}/Contents/MacOS/top-bar"];
          EnvironmentVariables.SOURCE = menus.source; # restarts it when it's replaced
          RunAtLoad = true;
          KeepAlive = true;
          LimitLoadToSessionType = "Aqua";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/top-bar.log";
          StandardOutPath = StandardErrorPath;
        };
      };
    };

  programs.sketchybar = {
    enable = true;
    config.text = ''
      . ${./colors.sh}
      RIFT=${rift}/bin/bar-rift
      STATUS=${status}/bin/bar-status
      SONORA=${sonora}
      MENU=${tools}/bin/menu
      BONNIE=${bonnie}
      ${builtins.readFile ./bar.sh}
      # This also runs when dark mode flips, and the window border (../border.nix) has to follow.
      if /usr/bin/pgrep -xq borders; then ~/.config/borders/bordersrc & fi
    '';
  };
}
