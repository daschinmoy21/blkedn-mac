# A thin line around the focused window: white in dark mode, black in light mode.
# bar/default.nix runs its config again when the mode flips.
{
  services.jankyborders = {
    enable = true;
    settings = {
      style = "round";
      width = "2.0";
      hidpi = "on";
      active_color = ''$([ "$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null)" = Dark ] && echo 0xffffffff || echo 0xff000000)'';
      inactive_color = "0x00000000";
    };
  };
}
