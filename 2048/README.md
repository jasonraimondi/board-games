# 2048

The number puzzle for one player, on Board. Swipe to slide the tiles: two tiles with the same value become one, up to 2048 and beyond. The tiles show plain numbers or one of two sets of pictures.

[![A game in progress with the Through Time tiles: clay homes, from a tent for 2 to a house among the stars for 8192. Score and best score are on the left, the buttons on the right.](../docs/screenshots/2048/2026-12-29-10-through-time.webp)](../docs/screenshots/2048/2026-12-29-10-through-time.webp)

<p>
  <a href="../docs/screenshots/2048/2026-12-29-08-2048-max-vanish.webp"><img src="../docs/screenshots/2048/2026-12-29-08-2048-max-vanish.webp" width="49%" alt="The number tiles in 2048 max: two 2048 tiles have just met and vanished for 4096 points."></a>
  <a href="../docs/screenshots/2048/2026-12-30-01-new-game.webp"><img src="../docs/screenshots/2048/2026-12-30-01-new-game.webp" width="49%" alt="The panel for a new game, with three sets of tiles and two ways to play: Endless and 2048 max."></a>
</p>

[More pictures, and how the game grew](../docs/screenshots/README.md#2048)

**How to play:** swipe anywhere except on a button. The tiles slide as far as they can, and then a new one appears. The game in progress, the best scores, the chosen tiles and the sound setting survive closing the app.

**New game** shows the tiles, with the last ones chosen, and the two ways to play. A tap on a way starts the game. The tiles can still be changed until the first slide; then they stay until the next new game. A game keeps its way until the end, and each way has its own best score.

- **Endless:** a 2048 wins. Then stop, or keep going to 4096 and more.
- **2048 max:** play for the highest score until no tile can move. Two 2048 tiles that meet vanish for 4096 points.

In 2048 max, both places of the pair are free at once: the tiles behind slide on, and may merge with what is in front. A 2048 made in a move cannot vanish in that same move, as every tile merges once in a move. Two pairs in one move both count. A move that only makes a pair vanish is a move, so a full table with such a pair is not over.

It is a Godot game in GDScript alone. An earlier web version is on the branch `jason/feat/2048`.

## Build on this Mac

Use Godot 4.6.3 with its Android export templates, Temurin 17, and the Android SDK paths in `build.sh`.

```sh
bash build.sh test               # rules, swipes and whole games, in about ten seconds
bash build.sh play               # a window; drag with the mouse to swipe
bash build.sh pictures <folder>  # saves pictures of the game and measures its frames
bash build.sh apk                # build/2048-debug.apk, and checks its signer
```

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout. The SDK reads no touches without a model, although this game uses only fingers. The first Gradle run needs internet, or a copy of `build/home/gradle/` from another checkout.

**Signing key.** `build.sh apk` works only with the one key that all Godot games share. If it is missing here, the script stops and prints the command that copies it.

## Install

Only after approval, with a paired Board Connect CLI: `board-connect install build/2048-debug.apk --launch`. The app is `fun.boardtable.twentyfortyeight`.

## Feel

Every number that decides the feel is in `feel.gd`, with its meaning. They are first choices, not yet tried on Board. Change them there and nowhere else.

- The tiles follow a finger from 4 pixels (1 mm) on, pixel for pixel, in the direction that is becoming clear. Only the tiles that would slide follow, and none passes its new cell. On the diagonal they stay.
- A swipe counts once, while the finger is down, at 36 pixels (10 mm) within 34 degrees of up, right, down or left. The slide starts where the tiles are.
- A finger that turns back takes the tiles with it. If it lifts, they spring back.
- A touch that has not gone 8 pixels in 0.6 seconds is a resting hand until it lifts. So are two touches that land within 0.08 seconds, and three that land within 0.6 seconds. Two fingers that both move before either has swiped are a pinch.
- The other hand may swipe while the first is still down.
- A slide takes 0.11 seconds. The merge, the new tile and the sound come at 0.07 seconds, when the tiles meet. A new swipe never waits for that.

If the sound is late or early on Board, change `SOUND_LEAD`.

## Add your own tiles

1. Make a folder in `skins/`, for example `skins/animals/`.
2. Put in one square picture for each value, 400x400 pixels, named after the value: `2.png`, `4.png`, `8.png`, `16.png`, `32.png`, `64.png`, `128.png`, `256.png`, `512.png`, `1024.png`, `2048.png`. The highest value possible is `131072.png`. PNG, JPG, WebP and SVG all work.
3. Add one line to the list in `skins.gd`: `{"id": "animals", "name": "Animals"},`. The `id` is the folder name.

A tile is 200 pixels (55 mm) wide on Board, and 400 pixels shrink to exactly half, which stays sharpest. Draw bold shapes. The game rounds the corners and puts the value in a small label at the bottom right, so keep that corner free: about 45% of the width and 21% of the height for 2048. Values above the largest picture show that picture with a gold frame and a larger gold label. A gap below it shows the number tile, so a skin can be played before it is finished. The panel has room for six skins.

**Ancient Egypt** is in `skins/egypt/`: one home that grows from a reed hut at 2 to a palace at 2048, then to a golden city at 8192. The values from 16384 on share the picture of 8192. `prompts.txt` there has the text and the reference pictures for each picture. To change one, put a new 400x400 picture over the old one, with the same name.

**Through Time** is in `skins/homes/`: clay toys of homes from old to new, from a caveman's tent at 2 to a sky house at 2048, a home on Mars at 4096 and a house among the stars at 8192. Every home is a little bigger than the one before, also in the picture: `prompts.txt` has the share of the tile for each. The values from 16384 on share the picture of 8192. To change one, do as for Ancient Egypt.

## Files

| File | Contents |
|---|---|
| `main.gd` | Touches, buttons, Board's menu, score |
| `rules.gd` | The rules, without anything on the screen |
| `swipes.gd` | Which touches are a swipe, and how far the tiles lean |
| `grid.gd`, `tile.gd`, `burst.gd` | The tiles, their movement, and the vanishing of two 2048 tiles |
| `panel.gd`, `paint.gd` | The panels over the grid, and colors, text and boxes |
| `saved.gd`, `skins.gd`, `sound.gd` | The saved game, the tile pictures, the sounds |

The typeface is Roboto, under the license in `font/OFL.txt`.
