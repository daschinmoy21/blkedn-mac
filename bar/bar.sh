# shellcheck shell=bash disable=SC2154
# Lays out the bar; default.nix adds the colors and script paths. rift.sh and status.sh fill it in.
TEXT=".AppleSystemUIFont"
SYMBOLS="Symbols Nerd Font:Regular:14.0"
APPS="sketchybar-app-font:Regular:13.0"

bar=(
  --bar position=top height=33 color="$BG" padding_left=12 padding_right=14
  topmost=off sticky=on shadow=off font_smoothing=on
  --default updates=when_shown padding_left=0 padding_right=0
  icon.font="$SYMBOLS" icon.color="$MID" icon.padding_left=0 icon.padding_right=0
  label.font="$TEXT:Medium:12.5" label.color="$MID" label.padding_left=0 label.padding_right=0
  background.height=22 background.corner_radius=6 background.drawing=off

  --add event rift
  --add event appearance AppleInterfaceThemeChangedNotification

  # Bonnie's menu
  --add item bonnie left
  --set bonnie icon="󰏩" padding_right=12 click_script="$BONNIE menu"
)

# Workspaces
for n in 1 2 3 4 5 6 7 8 9; do
  bar+=(
    --add item "ws.$n" left
    --set "ws.$n" drawing=off width=24 label="$n" label.width=24 label.align=center
    background.drawing=on background.color="$CLEAR"
    click_script="/opt/homebrew/bin/rift-cli execute workspace switch $((n - 1))"
  )
done

# The column strip
bar+=(--add item gap left --set gap width=14)
for n in 0 1 2 3 4 5 6 7 8 9 10 11; do
  bar+=(
    --add item "col.$n" left
    --set "col.$n" drawing=off padding_right=4 label.font="$APPS" label.align=center
    background.drawing=on background.color="$CLEAR"
  )
done

bar+=(
  # Title of the focused window
  --add item title left
  --set title padding_left=10 label.font="$TEXT:Regular:12.0"

  # What Sonora plays, on the other side of the notch. Paused, only the icon stays.
  # Click to play or pause, right-click to skip. song-watch in default.nix sends the event.
  --add event song
  --add item song e
  --set song drawing=off updates=on padding_left=14 icon.padding_right=6 label.font="$TEXT:Regular:12.0"
  script="$STATUS" click_script="if [ \"\$BUTTON\" = right ]; then $SONORA next; else $SONORA toggle; fi"
  --subscribe song song system_woke

  # Right side, from the edge inwards, all in one shade and weight. A click opens macOS's own pop-up.
  --add item clock right
  --set clock update_freq=5 script="$STATUS"
  click_script="$MENU clock"
  --subscribe clock system_woke

  --add item date right
  --set date padding_right=9 click_script="$MENU clock"

  --add item battery right
  --set battery padding_right=18 icon.padding_right=5 update_freq=60 script="$STATUS"
  click_script="$MENU battery"
  --subscribe battery power_source_change system_woke

  --add item wifi right
  --set wifi padding_right=16 update_freq=30 script="$STATUS"
  click_script="$MENU wifi"
  --subscribe wifi wifi_change system_woke

  --add item volume right
  --set volume padding_right=16 icon.padding_right=5 update_freq=30 script="$STATUS"
  click_script="$MENU sound controlcenter"
  --subscribe volume volume_change system_woke

  # Filled in every 2 seconds by stats-watch in default.nix. Fixed widths, so that nothing shifts as they change.
  --add item upload right
  --set upload padding_right=14 icon="↑"
  --add item download right
  --set download padding_right=6 icon="↓"
  --set '/.*load/' icon.font="$TEXT:Medium:12.5" icon.padding_right=3 label.width=33
  --add item memory right
  --set memory padding_right=12 icon="󰍛" icon.padding_right=4 label.width=30
  --add item cpu right
  --set cpu padding_right=8 icon="󰓅" icon.padding_right=4 label.width=30

  # Never drawn: these run the scripts
  --add item rift left
  --set rift drawing=off updates=on update_freq=30 script="$RIFT"
  --subscribe rift rift front_app_switched space_change display_change system_woke
  --add item appearance left
  --set appearance drawing=off updates=on script="[ \"\$SENDER\" = appearance ] && sleep 0.3 && sketchybar --reload"
  --subscribe appearance appearance
)

sketchybar "${bar[@]}"
sketchybar --update
