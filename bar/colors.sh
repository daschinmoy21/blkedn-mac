# shellcheck shell=bash disable=SC2034
# The same greys as ../mono. Format: 0xAARRGGBB.
if [ "$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null)" = Dark ]; then
  BG=0xff000000     # bar
  FG=0xffffffff     # what matters now
  MID=0xffc8c8c8    # the rest
  DIM=0xff5a5a5a    # out of view, empty, off
  CELL=0xff1c1c1c   # a column that's on screen
  FOCUS=0xff3d3d3d  # the focused column
else
  BG=0xffffffff
  FG=0xff000000
  MID=0xff3a3a3a
  DIM=0xffa6a6a6
  CELL=0xffececec
  FOCUS=0xffcfcfcf
fi
CLEAR=0x00000000
