# Caret Cursor

A little blue caret in sunglasses that chases your Mac pointer. It has two feet, four looks, and occasionally very poor manners.

[Download for macOS](https://github.com/daehyeon-mun/caret-cursor/releases/latest/download/Caret-Cursor.zip) · [Watch the demo](https://github.com/daehyeon-mun/caret-cursor/releases/latest/download/Caret-Cursor.mp4)

[![Caret follows the pointer, tries on hats and reacts to gestures](https://github.com/daehyeon-mun/caret-cursor/releases/latest/download/Caret-Cursor.gif)](https://github.com/daehyeon-mun/caret-cursor/releases/latest/download/Caret-Cursor.mp4)


## Getting started

Requires macOS 14 or later and a Metal-capable Mac. The zip contains a universal app for Apple silicon and Intel.

1. Unzip the download, move **Caret Cursor** to Applications and open it.
2. The app is ad hoc signed and has not been notarized by Apple. If macOS says “Caret Cursor Not Opened”, choose **Done**. If you trust the download, go to **System Settings → Privacy & Security** and choose **Open Anyway** next to Caret Cursor. See [Apple’s instructions](https://support.apple.com/en-us/102445).
3. Choose **Bare**, **Santa**, **Beanie** or **Gang** and adjust the size. Press **Done** to send your companion to the desktop.

Click the blue character in the menu bar or reopen the app to bring back the controls. Use the switch to pause following or **Quit** to exit. The panel shows a larger live preview while the desktop companion is hidden. Your style, glasses and size are saved on this Mac.

## Sunglasses and expressions

**Auto** flips the shades up when Caret slows down and takes them off for naps, hearts and dizzy spells. Choose **On**, **Up** or **Off** to keep them in one position. Click the preview for a wink.

**Gang** wears a sideways cap, red bandana and gold hoop. Look for the cheek scar and a square gold tooth. Each look has its own expression, from Bare’s wide eyes to Beanie’s wink.

## Try it

| Your move | Caret's reaction |
| --- | --- |
| Move slowly, then quickly | Turn with the pointer, walk, then run. Move up to see Caret from behind |
| Left-click | Spot the click, hop onto it and spring back as the blue marks fade |
| Right-click | Turn around, puff a cloud over the click and blush |
| Middle-click | Jump in place |
| Drag or scroll | Dangle or somersault |
| Wiggle back and forth | Hearts for a gentle wiggle, dizzy stars for a fast one |
| Leave the pointer still | Sit, stretch, play with a ball and fall asleep |
| Move after a nap | Wake up with a hop |
| Press **Fart** | A little spin, a green puff and bright red cheeks |

The occasional surprise puff also happens during a long rest. Try the reaction buttons and **More moves** to see the animations on demand.

Caret leaves the system pointer visible. Its transparent window ignores mouse input. It reads pointer position, pressed buttons and mouse event counts locally. It doesn't read the screen or keyboard. The app is silent. The demo adds sound effects.

## Build and test

With current Xcode command line tools on a Mac, run the following from the project root.

```sh
./test.sh
./build.sh
open "build/Caret Cursor.app"
```

Use `./build.sh --local` for a quicker single-architecture build without the zip. The Metal shader compiles at launch. No package manager or separate Metal compiler is needed. Motion tests exercise timed gestures and screen edges. Render tests check the character bounds on the GPU.

## Credits

The character is based on the supplied blue caret illustrations. The [Cat Cursor project](https://github.com/brocketdesign/cat-cursor) inspired the gesture vocabulary and [Bitan Paul's video](https://x.com/bitan_builds/status/2136829971310223482) inspired the movement. The procedural model, poses and app are original to this project.
