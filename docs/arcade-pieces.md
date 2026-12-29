# The Arcade Pieces by identifier

Board publishes no list of these. They were read on the user's own Board on 2026-12-29, with all eight Pieces standing at once, through the Web SDK's `glyphId` and the Arcade model whose SHA-256 is in `scrap-salvo/arcade.sha256`. Another model may number them differently.

| `glyphId` | Piece | Color |
|---|---|---|
| 0 | a finger, not a Piece | |
| 1 | Robot | Yellow |
| 2 | Robot | Purple |
| 3 | Robot | Orange |
| 4 | Robot | Pink |
| 5 | Spaceship | Pink |
| 6 | Spaceship | Yellow |
| 7 | Spaceship | Purple |
| 8 | Spaceship | Orange |

## Colors

| Color | Median | Most common |
|---|---|---|
| Purple | `#5b3be0` | `#5c3ce4` |
| Orange | `#f06f00` | `#f47404` |
| Pink | `#e82c86` | `#ec348c` |
| Yellow | `#efc314` | `#f4cc2c` |

Board publishes no color values that we could find. These were measured on 2026-12-29 from Board's product picture, https://board.fun/cdn/shop/files/game-piece-set__arcade__center.png, on the evenly lit face of each Spaceship. The Robots read darker there, because more of them is in shadow. Use the medians.

## Direction

In the same reading, Spaceships with the nose to the top edge of the screen gave an `orientation` of 87 to 95 degrees, and one turned a little clockwise gave 105. So up is about 90, and clockwise counts up. Which way a Robot's face points at a given angle was not checked.

Not checked in Godot: neither the numbers nor the angles. The Godot SDK says that it corrects the angle itself.
