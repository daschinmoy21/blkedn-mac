# shellcheck shell=bash disable=SC2154
# Fills in the left side from what Rift reports: workspaces, the column strip and the window title.
# Rift runs `sketchybar --trigger rift` on every change; that's (re)registered here because Rift forgets it
# when it restarts.
hide_all=(--set '/ws\..*/' drawing=off --set '/col\..*/' drawing=off --set title drawing=off)

if ! subscribed=$(rift-cli subscribe list-cli 2>/dev/null); then
  sketchybar "${hide_all[@]}" # Rift isn't running
  exit 0
fi
bar=$(command -v sketchybar)
if ! jq -e --arg bar "$bar" 'any(.cli_subscriptions[]; .command == $bar)' <<<"$subscribed" >/dev/null; then
  for event in workspace_changed windows_changed focused_window_changed window_title_changed layout_changed; do
    rift-cli subscribe cli --event "$event" --command "$bar" --args=--trigger --args=rift >/dev/null
  done
fi

screen=$(rift-cli query displays | jq '[.[] | select(.is_active_context)][0].frame.size.width // 1710')
state=$(rift-cli query workspaces)

# One line per workspace, then one per column, then the title; fields are separated by tabs.
lines=$(jq -r --argjson screen "$screen" '
  (.[] | ["ws", .index + 1, .is_active, .window_count] | @tsv),
  (map(select(.is_active))[0] // empty | .windows as $all
    | ([$all[] | select((.is_floating | not) and .layout_position.column != null)]
      | group_by(.layout_position.column)[:12] | to_entries[]
      | (.value | sort_by(.layout_position.row)) as $w
      | ["col", .key, any($w[]; .is_focused),
          ($w[0].frame | (.origin.x + .size.width > 20) and (.origin.x < $screen - 20)),
          ($w[0].frame.size.width / $screen),
          ($w[0].id | tojson | @base64),
          ($w | map(.app_name // "?") | join("|"))] | @tsv),
    (["title", ($all | map(select(.is_focused))[0].title // "" | gsub("[\t\n]"; " "))] | @tsv),
    ($all[] | select(.is_focused and (.app_name // "" | IN("Helium", "Safari", "Google Chrome", "Firefox", "Ladybird")))
      | ["page", (.title // "" | gsub("[\t\n]"; " "))] | @tsv))
' <<<"$state")

. "$ICON_MAP" # __icon_map "App" sets icon_result

args=()
workspaces=0
columns=0
strip=0
while IFS=$'\t' read -r kind a b c d e f; do
  case $kind in
    ws)
      if [ "$b" = true ] || [ "$c" -gt 0 ]; then workspaces=$((workspaces + 1)); fi
      if [ "$b" = true ]; then
        args+=(--set "ws.$a" drawing=on background.color="$FG" label.color="$BG")
      elif [ "$c" -gt 0 ]; then
        args+=(--set "ws.$a" drawing=on background.color="$CLEAR" label.color="$MID")
      else
        args+=(--set "ws.$a" drawing=off) # like niri, empty ones aren't shown
      fi
      ;;
    col)
      icons=""
      IFS='|' read -ra apps <<<"$f"
      for app in "${apps[@]}"; do
        icon_result=":default:"
        __icon_map "$app"
        icons+="$icon_result"
      done
      # 58 points for a full-width column, but never too narrow for its icons.
      width=$(awk -v r="$d" -v n="${#apps[@]}" 'BEGIN { w = 58 * r; m = 12 + 16 * n; printf "%d", (w > m ? w : m) }')
      fill=$CLEAR color=$DIM
      if [ "$c" = true ]; then fill=$CELL color=$MID; fi
      if [ "$b" = true ]; then fill=$FOCUS color=$FG; fi
      id=$(base64 -d <<<"$e")
      args+=(--set "col.$a" drawing=on width="$width" label.width="$width" label="$icons"
        label.color="$color" background.color="$fill"
        click_script="/opt/homebrew/bin/rift-cli execute window focus --window-id '$id'")
      columns=$((a + 1))
      strip=$((strip + width + 4))
      ;;
    page) "$BONNIE" title <<<"$a" & ;; # he works or watches along, depending on the site
    title)
      # As much of it as fits before the notch, at about 7 points a letter.
      room=$(((745 - 62 - 24 * workspaces - strip) / 7))
      if [ -n "$a" ] && [ "$room" -ge 10 ]; then
        title=$(jq -Rr -L "$JQ" --argjson n "$((room < 60 ? room : 60))" 'include "fit"; fit($n)' <<<"$a")
        args+=(--set title drawing=on label="$title")
      else
        args+=(--set title drawing=off)
      fi
      ;;
  esac
done <<<"$lines"
for ((n = columns; n < 12; n++)); do args+=(--set "col.$n" drawing=off); done

sketchybar --animate tanh 10 "${args[@]}"
