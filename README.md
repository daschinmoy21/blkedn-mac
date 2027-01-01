# Bonnie

A very fun dog who drops by at the bottom of your Mac's screen.

He peeks in from the edge, strolls and sniffs around, comes to see what you're doing, or asks you to play. Sometimes he chases a frisbee. Then he runs off again, or goes to sleep in the bottom right corner.

- **Click** him to pet him, or to wake him up. Keep petting and he spins.
- **Drag** him to move him. Drop him from high up and he comes down by parachute. If he's asleep in your way, put him somewhere else and he sleeps on there.
- **Right-click** him, or click the paw in the menu bar, to call him, throw a frisbee, send him to bed, and choose how often he visits.

Needs macOS 14 or later. He asks for no permissions, and never goes online.

## Install

1. Unzip `Bonnie.zip` and drag Bonnie into Applications.
2. Open him. The first time, macOS says it can't check the app, because it isn't signed with a paid Apple developer account. Go to System Settings > Privacy & Security, scroll down and click **Open Anyway**.
3. To have him there every day, click the paw in the menu bar and choose **Open at Login**.

## Build

`./build.sh` makes the app and `Bonnie.zip`. It needs Apple's command line tools (`xcode-select --install`). With Nix: `nix build`.

## Shortcuts

For a keyboard shortcut tool, `Bonnie.app/Contents/MacOS/Bonnie` takes `call`, `throw`, `bed`, `hide` or `menu`.
