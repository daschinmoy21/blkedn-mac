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

1. Open Terminal: press `Command+Space`, type `Terminal` and press Return.
2. Paste this and press Return:

   ```sh
   curl -fsSL https://raw.githubusercontent.com/daschinmoy21/bonnie/main/install.sh | sh
   ```

3. He comes running. To have him there every day, click the paw in the menu bar and turn on **Open at login**.

There's nothing else to install, and it asks for no password. The same line updates him. To remove him, turn off **Open at login**, choose **Quit** in his menu and drag Bonnie to the Trash, from the Applications folder inside your home folder.

## Build

`./build.sh` makes the app. `./build.sh share` also puts it in `Bonnie.zip`, which is what the line above installs: do that and push it when he's changed. It needs Apple's command line tools (`xcode-select --install`). With Nix: `nix build`.

## Shortcuts

| Keys | |
| --- | --- |
| `Option+C` | call him |
| `Option+D` | throw him a frisbee from the pointer |
| `Option+Shift+D` | hide or show him |

They're at the bottom of his menu as well. Started with `--agent`, he leaves the keys to your own tool.

For a keyboard shortcut tool, `Bonnie.app/Contents/MacOS/Bonnie` takes `call`, `throw`, `bed`, `hide` or `menu`. `check FILE [PICTURE]` looks a pet file over and draws it, and `add FILE` adds it.

macOS doesn't tell which website you're on, so by himself he only notices videos there. If you have a tool that knows the title of the browser's window, like a tiling window manager, pipe it to `Bonnie title`. Then he also knows Google Docs from YouTube. Only whether it's for work, films or music gets passed on, not the title.
