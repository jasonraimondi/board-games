# Twin Isle: Board, Pieces, and Rules

These rules were written from memory. Check them against a rulebook before treating them as a spec.

## Overview

A game for 2–4 players, about 15 minutes. Players draft two-square land tiles from a shared row and add them to a personal 5×5 island. The goal is large connected regions of matching terrain that contain stars, which multiply their score. Better tiles cost you turn order in the next round.

## The board

There is no central board, only a shared drafting area and one personal grid per player. The drafting area holds two columns of tiles: the current one and the next one.

## The pieces

- **48 land tiles:** Each is a 2×1 rectangle showing two terrain squares, which may match or differ. Some squares carry 1–3 stars. The backs are numbered 1–48, with higher numbers generally more valuable.
- **4 start tiles:** One single square per player, which counts as wild terrain.
- **4 home markers:** Decorative pieces that sit on the start tiles.
- **8 pawns:** Two in each of four colors, used to claim tiles and track turn order.

| Terrain | Squares | Squares with stars | Total stars |
|---|---|---|---|
| Field | 26 | 5 × 1★ | 5 |
| Forest | 22 | 6 × 1★ | 6 |
| Water | 18 | 6 × 1★ | 6 |
| Meadow | 14 | 2 × 1★, 2 × 2★ | 6 |
| Marsh | 10 | 2 × 1★, 2 × 2★ | 6 |
| Mine | 6 | 1 × 1★, 3 × 2★, 1 × 3★ | 10 |

Common terrain is easy to connect but has few stars. Rare terrain is the reverse.

## Tile distribution

Each number is one tile. A range means that many identical tiles.

| Tile | One square | Other square |
|---|---|---|
| 1–2 | Field | Field |
| 3–6 | Forest | Forest |
| 7–9 | Water | Water |
| 10–11 | Meadow | Meadow |
| 12 | Marsh | Marsh |
| 13 | Field | Forest |
| 14 | Field | Water |
| 15 | Field | Meadow |
| 16 | Field | Marsh |
| 17 | Forest | Water |
| 18 | Forest | Meadow |
| 19 | Field 1★ | Forest |
| 20 | Field 1★ | Water |
| 21 | Field 1★ | Meadow |
| 22 | Field 1★ | Marsh |
| 23 | Field 1★ | Mine |
| 24–27 | Forest 1★ | Field |
| 28 | Forest 1★ | Water |
| 29 | Forest 1★ | Meadow |
| 30–31 | Water 1★ | Field |
| 32–35 | Water 1★ | Forest |
| 36 | Field | Meadow 1★ |
| 37 | Water | Meadow 1★ |
| 38 | Field | Marsh 1★ |
| 39 | Meadow | Marsh 1★ |
| 40 | Mine 1★ | Field |
| 41 | Field | Meadow 2★ |
| 42 | Water | Meadow 2★ |
| 43 | Field | Marsh 2★ |
| 44 | Meadow | Marsh 2★ |
| 45 | Mine 2★ | Field |
| 46–47 | Marsh | Mine 2★ |
| 48 | Field | Mine 3★ |

## Setup

| Players | Tiles used | Pawns each | Tiles per column | Tiles each |
|---|---|---|---|---|
| 2 | 24 random | 2 | 4 | 12 |
| 3 | 36 random | 1 | 3 | 12 |
| 4 | All 48 | 1 | 4 | 12 |

1. Each player places their start tile and home marker in front of them.
2. Shuffle the tiles number side up and remove any unused ones unseen.
3. Draw one column of tiles, sort them by number (lowest at the top), then flip them to show the terrain.
4. Draw pawns at random. In that order, each pawn claims an unclaimed tile.
5. Deal, sort, and flip a second column beside the first.

## Turn structure

Pawns act from the top of the current column to the bottom, so whoever claimed the lowest-numbered tile goes first. On your turn:

1. **Place** the tile your pawn is on into your island.
2. **Claim** any unoccupied tile in the next column by moving your pawn onto it.

After every pawn has acted, the next column becomes the current one and a new column is dealt. In the final round there is nothing left to claim, so players only place.

## Placement rules

- Tiles can be rotated freely but must align to the grid without overlapping.
- At least one square of the new tile must share an edge with either the start tile or a square of the same terrain. Diagonals do not count.
- Only one matching edge is needed. Other touching edges may mismatch.
- The island, including the start tile, must fit within 5×5. The start tile does not have to end up in the center, so the boundaries are only fixed as you build.
- If a legal placement exists, you must make it, even if it hurts you. If none exists, discard the tile.
- Placed tiles never move.

## Scoring

A region is a group of same-terrain squares connected by edges. Each region scores:

**number of squares × total stars in the region**

- A region with no stars scores 0, whatever its size.
- Separate regions of the same terrain are scored separately.
- The start tile and empty spaces score nothing.

**Example:** 6 connected forest squares with 2 stars score 12. A separate 3-square forest with 1 star scores 3. A 7-square field with no stars scores 0.

## Winning

The highest total wins. Break ties by largest single region, then by most total stars. If players are still tied, they share the win.

## Optional variants

- **Centered home:** +10 points if your start tile is in the exact center of your finished 5×5.
- **Complete island:** +5 points if you filled the grid and discarded nothing.
- **Large two-player game:** Use all 48 tiles and build 7×7 islands.
- **Match play:** Play three games and add the scores.

## How it plays

- **Strong tiles cost tempo.** A high-numbered tile is usually better, but claiming it makes you act later next round, with fewer choices.
