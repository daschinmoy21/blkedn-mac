#!/bin/sh
# Builds build/Bonnie.app for Apple Silicon and Intel, and build/Bonnie.zip.
# `./build.sh share` also puts that here, where install.sh gets it from once it's pushed.
# Needs Apple's command line tools: xcode-select --install
set -e
cd "$(dirname "$0")"
app=build/Bonnie.app
rm -rf build
mkdir -p $app/Contents/MacOS $app/Contents/Resources
clang -fobjc-arc -O2 -Wall -Werror -arch arm64 -arch x86_64 -mmacosx-version-min=14.2 \
  -framework Carbon -framework Cocoa -framework CoreAudio -framework IOKit -framework QuartzCore -framework ServiceManagement src/main.m -o $app/Contents/MacOS/Bonnie
cp Info.plist $app/Contents/
cp Bonnie.icns .claude/skills/add-a-pet/SKILL.md $app/Contents/Resources/
cp -R pets $app/Contents/Resources/Pets
codesign --force --sign - $app
ditto -c -k --norsrc --noextattr --keepParent $app build/Bonnie.zip
echo "Built $app and build/Bonnie.zip"
if [ "$1" = share ]; then cp build/Bonnie.zip Bonnie.zip; fi
