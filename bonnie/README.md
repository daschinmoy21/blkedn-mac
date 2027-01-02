# Bonnie

A very fun dog who drops by at the bottom of your Mac's screen.

He peeks in from the edge, strolls and sniffs around, comes to see what you're doing, or asks you to play. Sometimes he chases a frisbee. Then he runs off again, or goes to sleep in the bottom right corner.

- **Click** him to pet him, or to wake him up. Keep petting and he spins.
- **Drag** him to move him. Drop him from high up and he comes down by parachute. If he's asleep in your way, put him somewhere else and he sleeps on there.
- **Right-click** him, or click the paw in the menu bar, for his menu: call him, throw a frisbee, send him to bed, and choose how often he visits. It also shows what he's up to.

- **Work**, and he sets up his desk in the corner and works along, with breaks. That goes for apps for writing, coding, studying and the like.
- **Watch something** in a browser or a video app, and he sits down in front of his TV with popcorn.
- **Play music** and he puts his headphones on.

Needs macOS 14.2 or later. He asks for no permissions, and never goes online.

## Add your own pet

Click the paw and choose **Add a Pet…**. Copy the instructions into a chat with an AI like Claude, attach a few photos of your pet, and paste its answer back. With more than one pet, you choose who visits in the same menu.

A pet is one small text file, so you can send it to a friend. They only have to open it. Yours are in `~/Library/Application Support/Bonnie`.

An AI that can run commands, like Claude Code, does all of it by itself. Open it in this folder, give it your photos, and ask it to add your pet. It follows [the add-a-pet skill](.claude/skills/add-a-pet/SKILL.md).

## Install

1. Unzip `Bonnie.zip` and drag Bonnie into Applications.
2. Open him. The first time, macOS says it can't check the app, because it isn't signed with a paid Apple developer account. Go to System Settings > Privacy & Security, scroll down and click **Open Anyway**.
3. To have him there every day, click the paw in the menu bar and choose **Open at Login**.

## Build

`./build.sh` makes the app and `Bonnie.zip`. It needs Apple's command line tools (`xcode-select --install`). With Nix: `nix build`.

## Shortcuts

For a keyboard shortcut tool, `Bonnie.app/Contents/MacOS/Bonnie` takes `call`, `throw`, `bed`, `hide` or `menu`. `check FILE [PICTURE]` looks a pet file over and draws it, and `add FILE` adds it.

macOS doesn't tell which website you're on, so by himself he only notices videos there. If you have a tool that knows the title of the browser's window, like a tiling window manager, pipe it to `Bonnie title`. Then he also knows Google Docs from YouTube. Only whether it's for work, films or music gets passed on, not the title.
