# blkedn-mac

macOS (home-manager) mirror of my NixOS config, **[blkedn](https://github.com/daschinmoy21/blkedn)**.
blkedn is the source of truth. This repo copies nothing from it: `flake.nix` takes blkedn as an input and
`home.nix` imports its modules straight from the input.

Mirrored today:

- **Neovim (nvf)**: `rice/nvf.nix`, including the LSPs nvf installs for its enabled languages, plus
  **Differ** (git review: `<leader>gd` changes, `<leader>gh` file history) and **Avante** (AI chat/edit, maps under `<leader>a`).
  Avante uses Claude Code here, with its login, so it needs no API key.
- **Fish + CLI tools**: `apps/fish.nix` and `apps/tui.nix` (fzf, zoxide, eza, fd, bat, bottom, numbat, lazygit).
- **claude-code**: from the `llm-agents` flake, pinned to the same version as blkedn.

- **niri's feel and keybinds**: [Rift](https://github.com/acsandmann/rift), set up in `rift.nix`. See [Window management](#window-management-rift).

- **Ghostty's look** (`ghostty.nix`): see-through with a blur, no title bar. The app itself comes from Homebrew.
- **Black-and-white theme** (`mono/`), dark and light, for Ghostty, Neovim, yazi, bat, fzf and git diffs. Mac only:
  blkedn keeps its ayu-dark. To go back, drop `./mono` from the imports in `home.nix`.

Helix and the rest of the Linux desktop stuff are left out.
It also reuses blkedn's pinned nixpkgs, home-manager and nvf, so the Mac gets the same nvim and plugin versions.

The differences from blkedn live in the "macOS overrides" block of `home.nix`:
Wayland/X11 clipboard providers are turned off (nvim uses `pbcopy`), `wl-clipboard` is stubbed out,
and the fish aliases (`build`, `update`, ...) run `home-manager` instead of `nh os switch`.

## First time on the Mac

Starting from a new Mac? Do these in order (Apple Silicon).
Home-manager needs no separate install: step 4 runs it straight from GitHub, and it then manages itself.

Already set up and just want the latest? Skip to [Staying in sync with blkedn](#staying-in-sync-with-blkedn).

**1. Install Nix** (skip if `nix --version` already works). The official installer, from <https://nixos.org/download/>:

```sh
sh <(curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install)
```

It asks for your password (it creates the `/nix` volume) and takes a few minutes.

**2. Check Nix works** (open a new terminal first so it's on your PATH):

```sh
nix --version
```

If `nix` is not found, run `. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh` or restart the terminal.

**3. Enable flakes** (not on by default with the official installer; the Determinate installer already has it):

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

**4. Clone and apply** (Apple Silicon only; nixpkgs 26.11 dropped Intel Macs):

```sh
git clone https://github.com/daschinmoy21/blkedn-mac ~/blkedn-mac && cd ~/blkedn-mac
nix run home-manager/master -- switch --flake .#mac -b backup
```

- `git` comes with the Xcode command line tools; macOS offers to install them on first use.
- The username defaults to `daschinmoy` (see `home.nix`). On another Mac, change it there, or add `--impure` to read `$USER`.
- `-b backup` renames any existing conflicting dotfile (e.g. `~/.config/nvim`) to `*.backup` instead of failing.
- The first run downloads and builds a lot; later runs are fast.
- If it warns about untrusted substituters, add your user to `trusted-users` in `/etc/nix/nix.conf` (or ignore it; it just builds more locally).

**5. Use it.** Open a new terminal and run `nvim`. Run `fish` to try the shell. From now on `home-manager` is on your PATH:

```sh
home-manager switch --flake ~/blkedn-mac#mac
```

Inside fish that command is just `build` (and `update` also bumps the flake inputs). Those are fish aliases, so they
don't exist in zsh.

**6. Launcher (optional).** Raycast on `Cmd+Space` is not installed by this repo. Install it yourself, and free the
chord first in System Settings > Keyboard > Keyboard Shortcuts > Spotlight.

### Making fish your shell (optional)

The Mac keeps zsh as the login shell. Either just type `fish`, or make it the default:

```sh
echo ~/.nix-profile/bin/fish | sudo tee -a /etc/shells
chsh -s ~/.nix-profile/bin/fish
```

Nix is already on fish's PATH: `home.nix` sources the Nix installer's fish profile and adds your Nix profile
(`~/.nix-profile/bin`) to PATH, because the installer only sets up zsh and bash. Without this, a fish login shell
shows `fzf was not found in path` and `Unknown command: zoxide`.

If you see those errors, you switched to fish before this config was applied. From fish, one time:

```fish
fish_add_path ~/.nix-profile/bin /nix/var/nix/profiles/default/bin
cd ~/blkedn-mac; git pull; nix flake update blkedn; home-manager switch --flake .#mac
```

Then open a new terminal tab. Check with `fish -c 'which nix home-manager fzf zoxide'`.
To get back to zsh meanwhile: `chsh -s /bin/zsh`.

`eza` is configured with icons, so use a [Nerd Font](https://www.nerdfonts.com/) in your terminal
(`brew install --cask font-iosevka-nerd-font`, or any Nerd Font).

### Adding something to PATH (or other fish config)

Don't append to `~/.config/fish/config.fish`: Nix owns it (read-only link into the store), so `>>` and even
`sudo` fail with "permission denied", and fish doesn't understand bash's `export PATH=...` anyway.
Edit `home.sessionPath` in `home.nix` instead (it already has `~/.local/bin` and `~/.npm-global/bin`, same as blkedn),
then `home-manager switch --flake .#mac`. It also covers `~/.cargo/bin`, `~/.bun/bin` and `~/go/bin`, so installers
that drop binaries there just work (their attempt to edit `config.fish` fails harmlessly).

Anything machine-local: put it in `~/.config/fish/local.fish`. It's loaded if present, and it's a normal writable file.
One-off in the current session: `fish_add_path ~/some/dir`.

Installing tools: `nix run nixpkgs#<tool>` to try one, `nix shell nixpkgs#<tool>` for a throwaway shell, or add it to
`home.packages` in `home.nix` to keep it.

## Window management (Rift)

niri only runs on Wayland, so `rift.nix` translates the binds from blkedn's `rice/niri/keybinds.nix` by hand for Rift,
a macOS tiling window manager with a niri-style scrolling layout. Change a bind in blkedn and you have to change it here too.

niri's `Mod` is **Option** and niri's `Alt` is **Command** (the same physical keys):

| Keys | Does |
|---|---|
| `Option+H/J/K/L` | focus (add `Shift` to move the window) |
| `Option+1..9`, `Option+U/I` | go to workspace N, next/previous |
| `Option+Ctrl+1..9` | send the window to workspace N |
| `Option+[` / `]` / `.` | pull a window into or out of a column |
| three-finger swipe left/right | scroll through the columns |
| `Option+R`, `Option+-/=` | cycle column width, resize |
| `Option+Q` / `W` / `Shift+F` | close, float, fullscreen |
| four-finger swipe up/down | next/previous workspace |
| `Option+Shift+Return` | drop-down terminal |
| `Option+C` | call Bonnie, the dog (the paw in the bar has his menu) |
| `Option+D` | throw Bonnie a frisbee from the pointer |
| `Option+Shift+D` | hide/show Bonnie (click to pet or wake him, drag to move him) |
| `Option+X`, or three fingers up (down closes it) | overview |
| `Option+Return` / `B` / `F`, `Option+Ctrl+N` | Ghostty, Helium, Finder, Obsidian |
| `Option+Z` | turn tiling off/on for this desktop |
| `Option+Shift+B` | flip macOS, Ghostty and Neovim between dark and light |
| `Option+Shift+/` | cheat sheet with these keys |

The top bar (`bar/`, SketchyBar) shows the workspaces, then the current one in miniature: a cell per column, filled if
it's on screen and brightest if it's focused. Click one to go there. Right of the notch is the song playing in Sonora
(click to play or pause, right-click to skip), then CPU, memory, network and volume, with headphones if sound goes there.
Clicking the volume, Wi-Fi, battery or clock opens macOS's own pop-up; allow `TopBar` (in `~/Applications`) under
Accessibility for that. The bar replaces the macOS menu bar, which is set to hide; move the pointer to the top edge to
get it back for a moment.

The full list, and the niri binds Rift can't do, are in `rift.nix`.

**First run:** `brew install acsandmann/tap/rift`, then `home-manager switch --flake .#mac`, then allow `Rift` in
System Settings > Privacy & Security > Accessibility (not listed? `+`, then pick `/opt/homebrew/opt/rift/Rift.app`).
Allow it under Screen & System Audio Recording too: the overview needs that to draw the windows, and won't open without it.
Update it with `brew upgrade rift`. It also needs "Displays have separate Spaces" on (the macOS default).
Don't run a second tiling window manager next to it.

### Bonnie

Bonnie the dog is his own app, in [`bonnie/`](bonnie/README.md), with his own flake. To move him to a repo of his own, with his history:

```sh
git subtree split --prefix=bonnie -b bonnie
git push <new repo> bonnie:main
```

Then point `bonnie.url` in `flake.nix` at that repo, and delete the folder.

A switch reloads the config in the running Rift. Log: `~/Library/Logs/rift.log`. Restart it with `launchctl kickstart -k gui/$(id -u)/org.nix-community.home.rift`
(in fish, `(id -u)` without the `$`).

## Staying in sync with blkedn

```sh
cd ~/blkedn-mac
git pull
nix flake update blkedn
home-manager switch --flake .#mac
```

If you change blkedn's nvim config, push blkedn first, then run the above.

## Adding more later

Import more modules from `"${inputs.blkedn}/..."` in `home.nix`. Anything that pulls in Linux-only packages
(e.g. `ghostty`, `zen-browser`) needs a mac override or a `lib.optionals
stdenv.isLinux` guard upstream in blkedn.
