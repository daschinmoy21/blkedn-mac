# shellcheck shell=bash disable=SC2154
# Fills in the right side. SketchyBar sets NAME (the item) and, for volume, INFO (the new level).
# The blank-looking quotes hold symbols from Symbols Nerd Font (battery, Wi-Fi, speaker).
case ${NAME:-} in
  clock)
    sketchybar --set clock label="$(date '+%-I:%M %p')" --set date label="$(date '+%a %-d %b')"
    ;;
  battery)
    power=$(pmset -g batt)
    percent=$(grep -Eo '[0-9]+%' <<<"$power" | head -1 | tr -d %)
    [ -n "$percent" ] || { sketchybar --set battery drawing=off; exit 0; } # a Mac without one
    levels=("" "" "" "" "")
    icon=${levels[$(((percent + 12) / 25))]} color=$MID
    if [ "$percent" -le 20 ]; then color=$FG; fi # low: it lights up
    if grep -q 'AC Power' <<<"$power"; then icon=" $icon" color=$MID; fi
    sketchybar --set battery drawing=on icon="$icon" icon.color="$color" label="$percent%" label.color="$color"
    ;;
  wifi)
    port=$(networksetup -listallhardwareports | awk '/Wi-Fi/ { getline; print $2 }')
    if ifconfig "$port" 2>/dev/null | grep -q 'status: active'; then
      sketchybar --set wifi icon="󰖩" icon.color="$MID"
    else
      sketchybar --set wifi icon="󰖪" icon.color="$DIM"
    fi
    ;;
  song)
    # Sonora's own command line. It prints nothing useful when Sonora isn't running, which hides the item.
    song=$("$SONORA" current 2>/dev/null | jq -r -L "$JQ" 'include "fit";
      select(.track != null) | (.track.artists | join(", ") | fit(12)) as $artist
        | .state, ([(.track.title | fit(26 - ($artist | columns))), $artist]
        | map(select(. != "")) | join("  ·  "))' 2>/dev/null) || song=
    case $song in
      '') sketchybar --set song drawing=off ;;
      paused*) sketchybar --set song drawing=on icon="󰐊" label.drawing=off ;;
      *) sketchybar --set song drawing=on icon="󰎈" label.drawing=on label="${song#*$'\n'}" ;;
    esac
    ;;
  volume)
    level=${INFO:-$(osascript -e 'output volume of (get volume settings)')}
    case $level in
      '' | *[!0-9]*) sketchybar --set volume drawing=off; exit 0 ;; # an output without a volume, like HDMI
      0) icon="󰝟" ;;
      [1-9] | [1-3][0-9]) icon="󰕿" ;;
      [4-6][0-9]) icon="󰖀" ;;
      *) icon="󰕾" ;;
    esac
    if [ "$(sensors output)" = headphones ]; then
      if [ "$level" = 0 ]; then icon="󰟎"; else icon="󰋋"; fi
    fi
    sketchybar --set volume drawing=on icon="$icon" label="$level%"
    ;;
esac
