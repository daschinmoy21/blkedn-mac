# A cat in the prompt, bigger cats in fastfetch, and Bonnie: a dog who drops by at the bottom of the screen.
# Bonnie is his own app (the bonnie input). The paw in the bar opens his menu, Option+C calls him, Option+D throws him
# a frisbee and Option+Shift+D hides or shows him (bar/ and rift.nix). bar/rift.sh tells him which site is open.
{
  inputs,
  pkgs,
  ...
}: let
  bonnie = inputs.bonnie.packages.${pkgs.stdenv.hostPlatform.system}.default;
in {
  home.packages = [bonnie];
  launchd.agents.bonnie = {
    enable = true;
    config = {
      ProgramArguments = ["${bonnie}/Applications/Bonnie.app/Contents/MacOS/Bonnie" "--agent"];
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false; # Quit in his menu means quit
      LimitLoadToSessionType = "Aqua";
    };
  };

  # The cat dies when a command fails, next to the exit code.
  programs.fish.functions.fish_prompt = ''
    set -l code $status
    set -l cat '^._.^'
    set -q SSH_TTY; and echo -n (prompt_login)' '
    echo -n -s (set_color --bold) (prompt_pwd) (set_color normal) (fish_vcs_prompt)
    if test $code -ne 0
      set cat '^x_x^'
      echo -n -s (set_color brblack) " $code" (set_color normal)
    end
    echo -n -s (set_color --bold) " $cat " (set_color normal)
  '';

  # fastfetch comes from Homebrew. It picks one of the cats by itself: awake, winking or asleep.
  xdg.configFile."fastfetch/config.jsonc".text = builtins.toJSON {
    logo = {
      type = "file";
      source = "${./cats}/*.txt";
      color."1" = "white";
      padding = {
        top = 1;
        left = 1;
        right = 2;
      };
    };
    display.color = {
      keys = "white";
      title = "white";
    };
    modules = ["break" "title" "separator" "os" "host" "uptime" "packages" "shell" "terminal" "cpu" "gpu" "memory" "disk" "battery"];
  };
}
