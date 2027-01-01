---
name: add-a-pet
description: Draw someone's own pet for the Bonnie Mac app from photos, as a .pet file, and add it to the app. Use when someone wants to put their dog, cat or any other pet into Bonnie, or change how one looks.
---

# Draw a pet for Bonnie

Bonnie is a Mac app with a small pixel art pet that visits the bottom of the screen. It peeks in, strolls, runs after a frisbee, sits, sleeps, and listens to music with headphones on. Each pet is one text file, drawn with letters. Your job is to draw the person's pet so well that they recognize it at once.

## The photos

Look at them closely before drawing. If there are none, ask for a few: one from the side, and one of the face. Note down:

- The shape: ears (standing, folded, hanging), snout (long, short, flat), tail (up, curled, bushy, short), legs (long, short), body (slim, round, fluffy).
- The colors, and where each one goes: mask, chest, paws, tail tip, patches, stripes.
- Anything only this pet has: a crooked ear, one white paw, a collar.

Those last ones matter most. Exaggerate them a little, because each picture is tiny.

## The file

```
name: Mochi
says: MEOW!

color # #140c08
color o #d98b4a
color w #f6f0e6
color e #8fd14f
blink e o

[walk1]
..........
```

- `name` comes first, with up to 30 letters.
- `says` is for the speech bubble when it wants to play: up to 8 letters, from A to Z, with spaces, `!` and `?`.
- `color` gives a letter its color. Any letter or sign will do, except `.` and `[`. Use 5 to 9 colors. Anything after the color is a comment.
- `blink e o` draws every `e` as `o` while the eyes are closed. Use a letter for the eyes that's used for nothing else.
- Each picture starts with its name in brackets, and ends with an empty line. `.` is see-through.

## The pictures

At most **26 wide and 19 high**. The pet always **faces right**, with its body to the right in every picture; the app mirrors it. Its face may turn towards the viewer, if that suits it better, as with a cat. The bottom row is the ground, so the feet go there. Shorter pictures are filled up at the top. Keep the body in the same columns from picture to picture, roughly in the middle, or it will jump about.

| Picture | What it shows |
| --- | --- |
| `walk1`, `walk2` | Standing and walking, from the side. Two steps, so the legs are in different places. Also used when it's picked up. |
| `run1`, `run2` | Running flat out. `run1` is stretched out with all legs away from the body, `run2` has the legs gathered below. |
| `sit1`, `sit2` | Sitting. Only the tail moves between the two. Also used at the desk and in front of the TV. |
| `sit3` | Like `sit1`, with an ear twitching. |
| `nap1`, `nap2` | Curled up or lying down, eyes closed. One of the two is breathing in: its back is a row higher. |
| `sniff1`, `sniff2` | Walking with its nose at the ground. |
| `bow1`, `bow2` | Wants to play: chest down, bottom up, and the tail wagging between the two. |
| `music1`, `music2` | Like `sit1`, wearing headphones: a band over the head and a cup on the near ear, or one on each side if both eyes show. In `music2` the head is a row lower, so that it nods. |

`walk1`, `sit1` and `nap1` have to be there. Something similar stands in for the others, but draw them all if you can: they're what makes it come alive.

It carries the frisbee in its mouth. If that isn't right for your pet, say where the middle of the frisbee goes after the name, as in `[run2 mouth 23.5 10.5]`: columns from the left and rows from the top of the full 26 by 19 picture. Without it, that's 23.5 and 9.5, or 22 and 9.5 when it sits. That matters for `walk1`, `walk2`, `run1`, `run2`, `sit1`, `sit2` and `sit3`.

The app adds the frisbee, a heart, a parachute, a desk with a laptop, and a TV by itself. Don't draw those.

## Drawing it well

- Start from Bonnie, whose file is a complete example (`pets/Bonnie.pet` here, or at the end of these instructions). Keep the poses and change the ears, snout, tail, proportions, colors and markings. For a cat, for instance: a short snout, a rounder head, a longer and thinner tail.
- Put a dark outline all around, one pixel wide. The pet has to show up on dark and on light screens.
- Give the head a good third of the height when it sits. The face is what people recognize.
- One pixel makes an eye. If the face is dark, make the eye light. A flat face can show both eyes, each with a dark pixel beside it.
- Use flat areas of color, and one darker shade for the ears, the back and the far legs. No dithering or soft edges.
- Count the columns. Every row of a picture should have the same number of letters.

## When you can run commands

1. Write the file, for example `Mochi.pet`, in a folder the person can find.
2. Check it and draw all the pictures on one sheet. Rows that are too short get a note, and the sheet shows the frisbee faintly where the mouth is. In the app that's `/Applications/Bonnie.app/Contents/MacOS/Bonnie`; with Nix it's `bonnie`.

   ```sh
   Bonnie check Mochi.pet sheet.png
   ```

3. Look at the sheet next to the photos. Would the person know their pet? Compare the ears, the snout, the markings and the outline, and check that the body stays in place between pictures. Improve it and check again, at least twice.
4. Show the sheet to the person and ask what they'd change.
5. When they like it, add it. It comes running onto the screen.

   ```sh
   Bonnie add Mochi.pet
   ```

   If they already have a pet with that name, the old file goes to the Trash.

## When you can't

Answer with the whole file in one code block, and nothing inside it but the file. Count every row before you send it. Then tell the person to copy it, click the paw in the menu bar, and choose **Add a Pet…**. If the app finds a mistake, it says which one. Fix it and send the whole file again.
