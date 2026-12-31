# Pixelorama

[Pixelorama](https://github.com/Orama-Interactive/Pixelorama), a pixel art editor, made ready for Board. Pixelorama is the work of Orama Interactive and its contributors, under the [MIT license](upstream/LICENSE). This folder is not by them and holds only our part: `fetch.sh` gets Pixelorama v1.2.5 itself.

[![Pixelorama with a simple brown house on the canvas, large drawing tools on the left, and the colors and palettes on the right.](../docs/screenshots/pixelorama/2026-12-30-01-drawing.webp)](../docs/screenshots/pixelorama/2026-12-30-01-drawing.webp)

The picture shows the screen of Pixelorama, by Orama Interactive and its contributors, under the same MIT license. [Date and version of this picture](../docs/screenshots/README.md#pixelorama)

What our part adds: a pause menu with Quit behind Board's settings button, nothing under that button on the main screen, larger controls, a name for each new picture, a backup of unsaved work, and a way to copy pictures to a computer.

## Use it

- **Draw:** tap New, then OK, and draw with one finger. Two fingers zoom and move the picture.
- **Save:** tap the disk at the top. The date and time are already filled in as the name, so nothing needs to be typed.
- **Copy to a computer:** tap File > Export for a PNG, then File > "Copy to computer...". Open the address it shows in a web browser on the same Wi-Fi. Anyone on that Wi-Fi can open the page, but only while the window is open.
- **Unsaved work:** Quit in Board's menu keeps a backup without asking. The next start offers to restore it: tap OK, then tap the newest session twice.

**Removing the app from Board deletes its pictures.** Copy them to a computer first. An update keeps them.

## Build on this Mac

Needs an Apple silicon Mac, Temurin 17, and the Android SDK with build tools 36.1.0 and NDK 28.1.13356709. The first build downloads more than 1 GB.

```sh
bash build.sh test <folder>   # uses the app in a window: draws, saves, exports, copies; pictures go to the folder
bash build.sh apk             # build/pixelorama-board.apk
```

It installs as `fun.boardtable.pixelorama`, with the signing key that the Godot games share. `build.sh` refuses any other key and prints the command that copies the right one.

## How it fits together

`fetch.sh` puts everything it gets into `build/`, which git ignores: Pixelorama at the exact commit of v1.2.5, Godot 4.8 checked against its published checksums, and the Board library from `../sdk/`. Then it adds our part:

| File | Contents |
|---|---|
| `upstream/board.patch` | Our changes to Pixelorama's own files. `upstream/LICENSE` belongs to it |
| `src/board_table.gd` | First settings, names, backups, and the free corner for the settings button |
| `src/share_dialog.gd` | The page that "Copy to computer..." shows |
| `java/` | Board's settings button and its menu, attached outside Godot so that they do not depend on Pixelorama's start |
| `tests/drive.gd` | The test. It hands strokes to the drawing tool directly, so it does not test a finger on the canvas |

It does not use the Board addon for Godot. The addon is made for Godot 4.6, while Pixelorama 1.2.5 needs 4.8, and it replaces Android's touches, which would lose zooming with two fingers.

## Tested

On Board on 2026-12-30: drawing, zoom, saving, copying to a computer, Board's menu with Quit, and unsaved work coming back.

Not tested on Board: Board's menu when Pixelorama fails to start, typing a name, long press, and Pieces on the glass.
