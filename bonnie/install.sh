#!/bin/sh
# Installs Bonnie, or updates him. Paste this in Terminal:
#   curl -fsSL https://raw.githubusercontent.com/daschinmoy21/bonnie/main/install.sh | sh
# He goes in your own Applications folder, so it asks for no password. He comes ready-made and only uses what's in macOS,
# so there's nothing else to install.
set -eu

from=${BONNIE_ZIP:-https://raw.githubusercontent.com/daschinmoy21/bonnie/main/Bonnie.zip}
app=$HOME/Applications/Bonnie.app

fail() {
  echo "Sorry, that didn't work: $1" >&2
  exit 1
}

# All of it is in here, so that half a download does nothing.
main() {
  [ "$(uname)" = Darwin ] || fail "Bonnie only lives on a Mac."
  version=$(sw_vers -productVersion)
  echo "$version" | awk -F. '{ exit !($1 > 14 || ($1 == 14 && $2 >= 2)) }' ||
    fail "Bonnie needs macOS 14.2 or later, and this Mac has $version. Update it in System Settings > General > Software Update."

  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  echo "Fetching Bonnie..."
  curl -fsSL --retry 3 "$from" -o "$work/Bonnie.zip" || fail "he couldn't be downloaded. Check your internet connection and try again."
  ditto -x -k "$work/Bonnie.zip" "$work" 2>/dev/null || fail "the download is broken. Try again."
  # macOS would refuse to open him, as he isn't signed with a paid Apple developer account.
  xattr -dr com.apple.quarantine "$work/Bonnie.app" 2>/dev/null || true
  codesign --verify --strict "$work/Bonnie.app" 2>/dev/null || fail "the download is broken. Try again."

  # An older one makes way.
  pkill -f "^$app/" || true
  mkdir -p "$HOME/Applications"
  if [ -e "$app" ]; then mv "$app" "$work/old.app"; fi
  mv "$work/Bonnie.app" "$app"
  open "$app" || fail "he's installed, but didn't start. Open Bonnie in the Applications folder inside your home folder."

  echo "Here he comes! Look at the bottom of your screen."
  echo "Click the paw at the top of the screen for everything he can do. Turn on \"Open at login\" there to have him every day."
}

main
