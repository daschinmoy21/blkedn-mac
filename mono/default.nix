# Black-and-white theme for the Mac, dark and light. Everything follows macOS's appearance, so
# Mod+Shift+B (rift.nix) flips it all at once. Replaces blkedn's ayu-dark in Neovim here only.
{
  inputs,
  lib,
  pkgs,
  ...
}: let
  # Neovim (base16). Same order of brightness in both, so what stands out in one does in the other.
  dark = {
    base00 = "#000000"; # Background
    base01 = "#0d0d0d"; # Lighter Background
    base02 = "#303030"; # Selection Background
    base03 = "#767676"; # Comments
    base04 = "#9a9a9a"; # Dark Foreground
    base05 = "#e0e0e0"; # Foreground
    base06 = "#f0f0f0"; # Light Foreground
    base07 = "#ffffff"; # Light Background
    base08 = "#d0d0d0"; # Variables
    base09 = "#b4b4b4"; # Constants
    base0A = "#d8d8d8"; # Types
    base0B = "#9a9a9a"; # Strings
    base0C = "#b8b8b8"; # Special
    base0D = "#ffffff"; # Functions
    base0E = "#ffffff"; # Keywords
    base0F = "#8a8a8a"; # Punctuation
  };
  light = {
    base00 = "#ffffff";
    base01 = "#f4f4f4";
    base02 = "#d4d4d4";
    base03 = "#767676";
    base04 = "#5f5f5f";
    base05 = "#1f1f1f";
    base06 = "#101010";
    base07 = "#000000";
    base08 = "#303030";
    base09 = "#4a4a4a";
    base0A = "#2a2a2a";
    base0B = "#5f5f5f";
    base0C = "#474747";
    base0D = "#000000";
    base0E = "#000000";
    base0F = "#6a6a6a";
  };

  # Terminal colors 0-15: black red green yellow blue magenta cyan white, then the bright ones.
  terminal = c: palette: {
    background = c.base00;
    foreground = c.base07;
    cursor-color = c.base07;
    cursor-text = c.base00;
    selection-background = c.base02;
    selection-foreground = c.base07;
    palette = lib.imap0 (i: color: "${toString i}=${color}") palette;
  };

  # btop: brighter means busier. No background of its own, so the terminal stays see-through.
  gradient = name: c: {
    "${name}_start" = c.base03;
    "${name}_mid" = c.base0B;
    "${name}_end" = c.base07;
  };
  btop = c:
    {
      main_bg = "";
      main_fg = c.base05;
      title = c.base07;
      hi_fg = c.base07;
      selected_bg = c.base02;
      selected_fg = c.base07;
      inactive_fg = c.base03;
      graph_text = c.base04;
      meter_bg = c.base02;
      proc_misc = c.base04;
      cpu_box = c.base03;
      mem_box = c.base03;
      net_box = c.base03;
      proc_box = c.base03;
      div_line = c.base02;
    }
    // lib.mergeAttrsList (map (name: gradient name c) ["temp" "cpu" "free" "cached" "available" "used" "download" "upload" "process"]);
  btopThemes =
    pkgs.linkFarm "btop-themes" (lib.mapAttrs (look: c:
        pkgs.writeTextDir "mono.theme" (lib.concatStrings (lib.mapAttrsToList (key: color: "theme[${key}]=\"${color}\"\n") (btop c)))) {inherit dark light;});
in {
  programs.ghostty = {
    settings.theme = "dark:mono-dark,light:mono-light";
    themes = {
      mono-dark = terminal dark [
        "#000000"
        "#ffffff"
        "#c8c8c8"
        "#a8a8a8"
        "#8a8a8a"
        "#d8d8d8"
        "#b8b8b8"
        "#e0e0e0"
        "#6a6a6a"
        "#ffffff"
        "#e8e8e8"
        "#c8c8c8"
        "#a0a0a0"
        "#f0f0f0"
        "#d8d8d8"
        "#ffffff"
      ];
      # Inverted, black and white included, so programs that print "white" text stay readable.
      mono-light = terminal light [
        "#ffffff"
        "#000000"
        "#404040"
        "#5a5a5a"
        "#707070"
        "#303030"
        "#4a4a4a"
        "#1f1f1f"
        "#8a8a8a"
        "#000000"
        "#202020"
        "#404040"
        "#606060"
        "#101010"
        "#303030"
        "#000000"
      ];
    };
  };

  programs.nvf.settings.vim = {
    theme.base16-colors = lib.mapAttrs (_: lib.mkForce) dark;
    visuals.nvim-web-devicons.setupOpts.color_icons = false;
    luaConfigRC.mono = inputs.nvf.lib.nvim.dag.entryBetween ["pluginConfigs"] ["theme"] ''
      local palettes = vim.json.decode([[${builtins.toJSON {inherit dark light;}}]])
      ${builtins.readFile ./mono.lua}
    '';
  };

  # btop itself comes from Homebrew. It saves its settings itself, so only these two are set here.
  programs.fish.functions.btop = {
    wraps = "btop";
    body = ''
      set -l look light
      test "$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null)" = Dark; and set look dark
      command btop --themes-dir ${btopThemes}/$look $argv
    '';
  };
  home.activation.btop = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [ -f ~/.config/btop/btop.conf ]; then
      run /usr/bin/sed -i "" -e 's/^color_theme = .*/color_theme = "mono"/' -e 's/^theme_background = .*/theme_background = false/' ~/.config/btop/btop.conf
    fi
  '';

  # These take their colors from the terminal.
  programs.bat.config.theme = "ansi";
  programs.fzf.defaultOptions = ["--color=bw"];

  # Red and green look alike in grey, so git diffs use bold for added and faded for removed.
  xdg.configFile."git/config".text = ''
    [color "diff"]
      meta = bold
      frag = brightblack
      old = brightblack
      new = bold
    [color "status"]
      added = bold
      changed = normal
      untracked = brightblack
  '';

  # yazi takes its text colors from the terminal too, but its icons come in fixed colors.
  xdg.configFile."yazi/theme.toml".text = ''
    [icon]
    globs = []
    dirs = []
    files = []
    exts = []
    conds = [
      { if = "dir", text = "" },
      { if = "!dir", text = "" },
    ]
  '';
}
