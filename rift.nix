# Rift: niri-style scrolling tiling for macOS, carrying the keybinds from
# blkedn's rice/niri/keybinds.nix. niri itself is Wayland-only, so unlike the
# rest of this repo the binds are translated here, not imported.
#
# The app comes from Homebrew, Rift's official way to install it: brew install acsandmann/tap/rift
# (0.9.7 or later, for the swipe-up overview). This file is its config and starts it at login, so leave
# `brew services` alone. It needs Accessibility permission (System Settings > Privacy & Security > Accessibility).
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # niri's Mod (Super) -> Option, niri's Alt -> Command: the same physical keys on a Mac
  # keyboard. Command as Mod would steal Cmd+1-9, Cmd+Q, Cmd+H, ... from every app.
  # (Rift spells Option "Alt" and Command "Meta".)
  mod = "Alt";
  alt = "Meta";

  workspaces = lib.range 1 9;
  forWorkspaces = f: lib.listToAttrs (map f workspaces);

  open = args: {exec = ["/usr/bin/open"] ++ args;};
  # A new window each time, like niri's spawn: Ghostty opens one when it's handed a folder (see ghostty.nix).
  ghostty = {
    exec = ["/bin/sh" "-c" "if /usr/bin/pgrep -xq ghostty; then exec /usr/bin/open -a Ghostty \"$HOME\"; else exec /usr/bin/open -a Ghostty; fi"];
  };

  # The cheat sheet (Mod+Shift+/). Keep it in step with `keys` below.
  # Groups are separated by a blank line: a title, then "keys<TAB>what it does".
  sheet = pkgs.writeText "rift-keys.txt" (lib.concatMapStringsSep "\n\n" (lib.concatStringsSep "\n") [
    [
      "windows"
      "⌥ H J K L\tfocus"
      "3 fingers ← →\tscroll columns"
      "⌥⇧ H J K L\tmove"
      "⌥ [  ]\tinto / out of column"
      "⌥ .\tout of column"
      "⌥ Q\tclose"
      "⌥ W\tfloat"
      "⌥⌃ W\tfocus floating / tiled"
    ]
    [
      "size"
      "⌥ R\tnext column width"
      "⌥ -  =\tnarrower / wider"
      "⌥⇧ -  =\tshorter / taller"
      "⌥⌃ C\tcenter column"
      "⌥⌘ F\tmaximize"
      "⌥⇧ F\tfullscreen"
    ]
    [
      "workspaces"
      "⌥ 1-9\tgo to"
      "⌥⌃ 1-9\tsend window to"
      "⌥ U  I\tnext / previous"
      "4 fingers ↑ ↓\tnext / previous"
      "⌥⌃⌘ ↓ ↑\tsend to next / previous"
      "⌥ X\toverview"
      "3 fingers ↑ ↓\topen / close overview"
    ]
    [
      "monitors"
      "⌥⌃ H J K L\tfocus"
      "⌥⌃⇧ H J K L\tsend window to"
    ]
    [
      "apps"
      "⌥ return\tGhostty"
      "⌥⇧ return\tdrop-down terminal"
      "⌥ B\tHelium"
      "⌥ F\tFinder"
      "⌥⌃ N\tObsidian"
    ]
    [
      "other"
      "⌥ Z\ttiling off / on"
      "⌥⇧ B\tdark / light"
      "⌥ C\tcall Bonnie"
      "⌥ D\tthrow Bonnie a frisbee"
      "⌥⇧ D\thide / show Bonnie"
      "⌥⇧ /\tthis list"
    ]
  ]);
  rift-keys = pkgs.runCommandCC "rift-keys" {} ''
    mkdir -p $out/bin
    $CC -fobjc-arc -O2 -Wall -Werror -framework Cocoa ${./rift-keys/main.m} -o $out/bin/rift-keys
  '';

  keys =
    # === Numbered Workspaces === (Rift numbers them from 0)
    # Mod+N  focus-workspace N
    forWorkspaces (n: lib.nameValuePair "${mod} + ${toString n}" {switch_to_workspace = n - 1;})
    # Mod+Ctrl+N  move-column-to-workspace N (moves the window, not the column)
    // forWorkspaces (n:
      lib.nameValuePair "${mod} + Ctrl + ${toString n}" {
        move_window_to_workspace = {
          workspace = n - 1;
          follow = true;
        };
      })
    // {
      # === System & Overview ===
      "${mod} + X" = "show_mission_control_all"; # toggle-overview
      "${mod} + O" = "show_mission_control_all";
      # show-hotkey-overlay; the same key closes it again.
      "${mod} + Shift + Slash" = {
        exec = ["/bin/sh" "-c" "/usr/bin/pkill -x rift-keys || exec ${rift-keys}/bin/rift-keys ${sheet}"];
      };

      # === Application Launchers ===
      "${mod} + T" = ghostty;
      "${mod} + Enter" = ghostty;
      "${mod} + Shift + Enter" = {exec = [(lib.getExe rift-drop)];}; # drop-down terminal
      "${mod} + B" = open ["-na" "Helium" "--args" "--new-window"]; # zen on blkedn
      "${mod} + Ctrl + N" = open ["-a" "Obsidian"];
      "${mod} + F" = open ["-a" "Finder"]; # thunar on blkedn

      # === Window Management ===
      "${mod} + Q" = "close_window";
      "${mod} + ${alt} + F" = "toggle_fullscreen_within_gaps"; # maximize-column
      "${mod} + Shift + F" = "toggle_fullscreen"; # fullscreen-window
      "${mod} + W" = "toggle_window_floating";
      "${mod} + Ctrl + W" = "toggle_focus_floating"; # switch-focus-between-floating-and-tiling

      # === Focus Navigation ===
      "${mod} + H" = {move_focus = "left";};
      "${mod} + J" = {move_focus = "down";};
      "${mod} + K" = {move_focus = "up";};
      "${mod} + L" = {move_focus = "right";};

      # === Window Movement === (left/right takes one window out of a stacked column)
      "${mod} + Shift + H" = {move_node = "left";};
      "${mod} + Shift + J" = {move_node = "down";};
      "${mod} + Shift + K" = {move_node = "up";};
      "${mod} + Shift + L" = {move_node = "right";};

      # === Monitor Navigation ===
      "${mod} + Ctrl + Left" = {focus_display = "left";};
      "${mod} + Ctrl + Right" = {focus_display = "right";};
      "${mod} + Ctrl + H" = {focus_display = "left";};
      "${mod} + Ctrl + J" = {focus_display = "down";};
      "${mod} + Ctrl + K" = {focus_display = "up";};
      "${mod} + Ctrl + L" = {focus_display = "right";};

      # === Move to Monitor === (moves the window, not the column)
      "${mod} + Shift + Ctrl + Left" = {move_window_to_display = {selector = "left";};};
      "${mod} + Shift + Ctrl + Down" = {move_window_to_display = {selector = "down";};};
      "${mod} + Shift + Ctrl + Up" = {move_window_to_display = {selector = "up";};};
      "${mod} + Shift + Ctrl + Right" = {move_window_to_display = {selector = "right";};};
      "${mod} + Shift + Ctrl + H" = {move_window_to_display = {selector = "left";};};
      "${mod} + Shift + Ctrl + J" = {move_window_to_display = {selector = "down";};};
      "${mod} + Shift + Ctrl + K" = {move_window_to_display = {selector = "up";};};
      "${mod} + Shift + Ctrl + L" = {move_window_to_display = {selector = "right";};};

      # === Workspace Navigation ===
      "${mod} + U" = {next_workspace = false;}; # focus-workspace-down (false: don't skip empty ones)
      "${mod} + I" = {prev_workspace = false;}; # focus-workspace-up
      "${mod} + Ctrl + Down" = {next_workspace = false;};
      "${mod} + Ctrl + Up" = {prev_workspace = false;};
      "${mod} + Ctrl + ${alt} + Down" = {
        move_window_to_workspace = {
          workspace = "next";
          follow = true;
        };
      };
      "${mod} + Ctrl + ${alt} + Up" = {
        move_window_to_workspace = {
          workspace = "prev";
          follow = true;
        };
      };

      # === Column Management ===
      "${mod} + BracketLeft" = {consume_or_expel_window = "left";};
      "${mod} + BracketRight" = {consume_or_expel_window = "right";};
      "${mod} + Period" = "unjoin_windows"; # expel-window-from-column

      # === Sizing & Layout ===
      "${mod} + R" = "switch_preset_column_width";
      "${mod} + Ctrl + C" = "center_selection"; # center-column
      "${mod} + Minus" = {resize_window_by = {amount = -0.1;};};
      "${mod} + Equal" = {resize_window_by = {amount = 0.1;};};
      "${mod} + Shift + Minus" = {resize_window_shrink = "vertical";}; # 5% steps, niri has 10%
      "${mod} + Shift + Equal" = {resize_window_grow = "vertical";};

      # === Mac only ===
      # Bonnie, the dog (./pets): call him, throw him a frisbee from the pointer, or hide and show him.
      "${mod} + C" = {exec = [bonnie "call"];};
      "${mod} + D" = {exec = [bonnie "throw"];};
      "${mod} + Shift + D" = {exec = [bonnie "hide"];};
      # Flip macOS between dark and light; mono/ and bar/ follow.
      "${mod} + Shift + B" = {
        exec = ["${flip}/bin/flip"];
      };
      "${mod} + Z" = "toggle_space_activated"; # turn tiling off/on for the current desktop
    };
  # Left out on purpose:
  #   Mod+arrows, Mod+Shift+arrows: Option+arrows is move/select by word in every Mac text field. HJKL does the same.
  #   Mod+Space (launcher): Raycast on Cmd+Space. Screenshots: Cmd+Shift+4/5. Lock: Ctrl+Cmd+Q.
  # No Rift equivalent: tabbed columns (Mod+V), first/last column (Mod+Home/End), move-workspace-up/down
  # (Mod+Shift+U/I), window height presets (Mod+Shift+R, Mod+Ctrl+R), expand column (Mod+Ctrl+F), wheel binds.

  settings = {
    settings = {
      default_disable = false; # tile from the start
      animate = true;
      # blkedn's niri leaves both of these off.
      focus_follows_mouse = false;
      mouse_follows_focus = false;
      hot_reload = false; # the config is a store path; a switch restarts Rift instead

      # Mirrors rice/niri/layout.nix.
      layout = {
        mode = "scrolling";
        scrolling = {
          column_width_ratio = 0.5;
          preset_column_widths = [0.5 0.66667 1.0];
          min_column_width_ratio = 0.1;
          max_column_width_ratio = 1.0;
          preserve_window_sizes = false; # new columns open at column_width_ratio, like niri
          focus_navigation_style = "niri"; # center-focused-column = "never"
          # Three fingers left/right scroll the columns, like niri. Rift takes that swipe away from macOS
          # (which would slide between desktops); four fingers still do that.
          gestures = {
            enabled = true;
            fingers = 3;
            invert_horizontal = true; # the windows follow your fingers, like natural scrolling
          };
        };
        gaps = {
          # None at the top: windows sit right under the bar, or the wallpaper shows as a stray strip between them.
          outer = lib.genAttrs ["left" "bottom" "right"] (_: 9) // {top = 0;};
          inner = lib.genAttrs ["horizontal" "vertical"] (_: 9);
        };
      };

      ui = {
        # The overview. Three fingers up opens it instead of macOS's Mission Control, down closes it.
        mission_control = {
          enabled = true;
          # Live pictures of the windows. Needs Screen Recording permission: without it the overview
          # doesn't open at all, so set this to false (app icons only) on a Mac that can't allow it.
          window_previews = true;
          gestures = {
            enabled = true;
            fingers = 3;
          };
        };
        # Workspace numbers in the menu bar.
        menu_bar = {
          enabled = true;
          display_style = "label";
        };
      };
    };

    virtual_workspaces = {
      default_workspace_count = lib.length workspaces;
      prevent_wrapping = true; # niri stops at the first/last workspace
      # Never tiled: System Settings and the pop-ups macOS puts up around it. Dialogs and sheets float anyway.
      app_rules =
        map (app_id: {
          inherit app_id;
          floating = true;
        }) [
          "com.apple.systempreferences"
          "com.apple.accessibility.universalAccessAuthWarn" # "... would like to control this computer"
          "com.apple.UserNotificationCenter" # other permission requests
          "com.apple.SecurityAgent" # password prompts
          "com.apple.coreservices.uiagent" # "... was downloaded from the internet"
          "com.apple.calculator"
        ]
        # Anything that can't be resized, like niri does. To tile one anyway: { app_id = "..."; floating = false; }
        ++ [
          {
            is_resizable = false;
            floating = true;
          }
        ];
    };

    inherit keys;
  };

  configFile = (pkgs.formats.toml {}).generate "rift-config.toml" settings;
  log = "${config.home.homeDirectory}/Library/Logs/rift.log";

  app = "/opt/homebrew/opt/rift/Rift.app";

  flip = pkgs.runCommandCC "flip" {} ''
    mkdir -p $out/bin
    $CC -O2 -Wall -Werror ${./mono/flip.c} -o $out/bin/flip
  '';

  bonnie = lib.getExe inputs.bonnie.packages.${pkgs.stdenv.hostPlatform.system}.default;
  rift-drop = pkgs.runCommandCC "rift-drop" {meta.mainProgram = "rift-drop";} ''
    mkdir -p $out/bin
    $CC -fobjc-arc -O2 -Wall -Werror -framework Cocoa ${./rift-drop/main.m} -o $out/bin/rift-drop
  '';
  rift-swipe = pkgs.runCommandCC "rift-swipe" {meta.mainProgram = "rift-swipe";} ''
    mkdir -p $out/bin
    $CC -fobjc-arc -O2 -Wall -Werror -framework Cocoa ${./rift-swipe/main.m} -o $out/bin/rift-swipe
  '';
in {
  # Four fingers up/down switch workspaces, so macOS's own swipe (Mission Control, App Exposé) is off for four.
  # Three fingers are the overview, which Rift takes from macOS by itself.
  launchd.agents.rift-swipe = {
    enable = true;
    config = {
      ProgramArguments = [(lib.getExe rift-swipe) "4"];
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      LimitLoadToSessionType = "Aqua";
    };
  };
  targets.darwin = {
    defaults = lib.genAttrs ["com.apple.AppleMultitouchTrackpad" "com.apple.driver.AppleBluetoothMultitouch.trackpad"] (_: {
      TrackpadFourFingerVertSwipeGesture = 0;
    });
    currentHostDefaults.NSGlobalDomain."com.apple.trackpad.fourFingerVertSwipeGesture" = 0;
  };
  # Makes the trackpad notice without logging out.
  home.activation.trackpad = lib.hm.dag.entryAfter ["setDarwinDefaults"] ''
    run /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u || true
  '';

  # A switch reloads the running Rift. Restarting it would lose the order of the columns.
  xdg.configFile."rift/config.toml" = {
    source = configFile;
    onChange = "/opt/homebrew/bin/rift-cli execute config reload || true";
  };

  launchd.agents.rift = {
    enable = true;
    config = {
      # No --config: it reads ~/.config/rift/config.toml, as it does when macOS reopens it.
      ProgramArguments = ["${app}/Contents/MacOS/rift"];
      RunAtLoad = true;
      KeepAlive = {
        SuccessfulExit = false;
        Crashed = true;
      };
      ProcessType = "Interactive";
      LimitLoadToSessionType = "Aqua";
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
