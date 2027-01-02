{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # Defaults to this Mac's user so a plain (pure) switch works. If your username
  # differs, change it here (or pass `--impure` to read $USER instead).
  user = let
    u = builtins.getEnv "USER";
  in
    if u == ""
    then "daschinmoy"
    else u;
in {
  imports = [
    # Mirrored verbatim from the main config. Edit nvim in blkedn, not here.
    "${inputs.blkedn}/rice/nvf.nix"
    "${inputs.blkedn}/apps/fish.nix" # fish (vi keys); aliases overridden below
    "${inputs.blkedn}/apps/tui.nix" # fzf, zoxide, eza, fd, bat, bottom, numbat, lazygit
    ./rift.nix # niri-style window manager, with blkedn's niri keybinds translated
    ./ghostty.nix # see-through Ghostty
    ./mono # black-and-white theme, dark and light
    ./border.nix # line around the focused window
    ./pets # cats in the terminal, and Bonnie the dog
    ./bar # top bar with the Rift workspaces and columns
  ];

  home.username = user;
  home.homeDirectory = "/Users/${user}";
  home.stateVersion = "25.05";
  programs.home-manager.enable = true;

  # Same as blkedn's home.nix. Put user-installed CLIs (claude, npm -g, pipx, ...) on PATH.
  # To add a dir, edit this list: ~/.config/fish/config.fish is read-only (managed by Nix).
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.npm-global/bin"
    # Mac extras: where common installers drop binaries (cargo install, bun, go install).
    "$HOME/.cargo/bin"
    "$HOME/.bun/bin"
    "$HOME/go/bin"
  ];

  nixpkgs.config.allowUnfree = true;

  # CLI agents from the same llm-agents flake blkedn uses. Add more here
  # (codex, pi, omp, ccusage, herdr are in blkedn's home.nix).
  home.packages = [
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
  ];

  # --- macOS overrides: the only place this repo differs from blkedn -----------
  # codex-acp is stubbed out in flake.nix, so avante defaults to Claude Code instead of codex.
  programs.nvf.settings.vim.assistant.avante-nvim.setupOpts.provider = lib.mkForce "claude-code";

  # tui.nix installs wl-clipboard (Wayland, Linux-only). Swap it for an empty
  # package here instead of editing blkedn. macOS has pbcopy/pbpaste built in.
  nixpkgs.overlays = [
    (final: prev: {wl-clipboard = final.emptyDirectory;})

    # avante can't start Claude Code with nixpkgs' package: it never installs libavante_acp, and
    # it names the native modules .dylib while Neovim only looks for .so (on macOS too).
    # Drop this once nixpkgs' avante-nvim ships lua/avante_acp.so.
    (final: prev: {
      vimPlugins = prev.vimPlugins.extend (_: plugins: {
        avante-nvim = plugins.avante-nvim.overrideAttrs (old: {
          # Inline edits: send Claude the selected code, not just the request.
          patches = (old.patches or []) ++ [./avante-acp-edit-context.patch];
          postInstall =
            old.postInstall
            + ''
              for m in acp repo_map templates tokenizers html2md; do
                cp ${plugins.avante-nvim.avante-nvim-lib}/lib/libavante_$m.dylib $out/lua/avante_$m.so
              done
            '';
        });
      });
    })
  ];

  # The Nix installer only wires zsh/bash into PATH, so a fish login shell starts without
  # `nix`, `home-manager`, fzf, zoxide, ... Source the installer's fish profile, then make sure
  # the profile dirs are on PATH (session-only, no-op for dirs that don't exist). This runs
  # before the fzf/zoxide integrations, which need those binaries.
  programs.fish.shellInit = lib.mkBefore ''
    if test -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish
      source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish
    end
    fish_add_path --path --move $HOME/.nix-profile/bin $HOME/.local/state/nix/profile/bin /nix/var/nix/profiles/default/bin
    fish_add_path --path ${lib.concatStringsSep " " config.home.sessionPath}
    # Writable escape hatch for machine-local fish config (not managed by Nix).
    test -f ~/.config/fish/local.fish; and source ~/.config/fish/local.fish
  '';

  # blkedn's aliases drive `nh os switch` (NixOS-only). Replace them with Mac equivalents.
  programs.fish.shellAliases = lib.mkForce {
    build = "home-manager switch --flake ~/blkedn-mac#mac";
    update = "nix flake update --flake ~/blkedn-mac && home-manager switch --flake ~/blkedn-mac#mac";
    scrub = "nix-collect-garbage --delete-older-than 7d";
    sweep = "nix-collect-garbage -v";
    assess = "nix-collect-garbage -v --dry-run";
  };

  # blkedn's clipboard providers are Wayland/X11 tools (Linux-only packages).
  # Neovim uses pbcopy/pbpaste on macOS automatically.
  programs.nvf.settings.vim.clipboard.providers = {
    wl-copy.enable = lib.mkForce false;
    xsel.enable = lib.mkForce false;
  };

  # avante.nvim requires mega.cmdparse (a Lua rock) that nvf doesn't pull in; without it
  # the DeferredUIEnter autocmd errors on startup.
  programs.nvf.settings.vim.luaPackages = ["mega-cmdparse" "mega-logging"];

  # Render markdown (headings, tables, code blocks) in avante's sidebar and in .md files.
  programs.nvf.settings.vim.languages.markdown.extensions.render-markdown-nvim = {
    enable = true;
    setupOpts.file_types = ["markdown" "Avante"];
  };

  # Differ (git review). blkedn had it in rice/nvf.nix until the 2026-12-11 merge dropped it.
  programs.nvf.settings.vim = {
    extraPlugins.differ = {
      package = pkgs.vimUtils.buildVimPlugin {
        pname = "differ";
        version = "0.1.0";
        src = inputs.differ;
      };
      setup = "require('differ').setup({})";
    };
    keymaps = [
      {
        key = "<leader>gd";
        mode = ["n"];
        action = "<cmd>Differ<cr>";
        desc = "Differ: changes";
      }
      {
        key = "<leader>gh";
        mode = ["n"];
        action = "<cmd>Differ history %<cr>";
        desc = "Differ: file history";
      }
    ];
  };
}
