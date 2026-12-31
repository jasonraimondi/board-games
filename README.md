# Board games

Games for [Board](https://board.fun). Each folder is a separate app with its own dependencies, tests and app ID.

| Picture | Game | What it is |
|---|---|---|
| [<img src="docs/screenshots/2048/2026-12-29-10-through-time.webp" width="280" alt="2048 with tiles of clay homes">](2048/) | [2048](2048/) | The number puzzle for one player, steered by swipes. The tiles are numbers or one of two sets of pictures |
| No picture: its screen shows copyrighted work of other people | [City Driver](city-driver/) | The Board part of a driving game for one player. The engine and the game file are not included |
| [<img src="docs/screenshots/hex-isle/2026-12-30-09-open-action-cards.webp" width="280" alt="the island of Hex Isle with four players">](hex-isle/) | [Hex Isle](hex-isle/) | An island settlement game for three or four people. Hands stay secret on phones, or lie open on the table |
| [<img src="docs/screenshots/pixelorama/2026-12-30-01-drawing.webp" width="280" alt="a brown house drawn in Pixelorama">](pixelorama/) | [Pixelorama](pixelorama/) | A pixel art editor by Orama Interactive, made ready for Board. A script fetches the editor itself |
| No picture: its screen shows copyrighted work of other people | [Pokémon TCG](pokemon-tcg/) | The 1999 card game for two people, or for one against the computer, with private hands on phones. Private home use only |
| [<img src="docs/screenshots/reef-pairs/2026-12-31-01-two-players.webp" width="280" alt="cards with sea creatures in Reef Pairs">](reef-pairs/) | [Reef Pairs](reef-pairs/) | A memory game with sea creatures for one or two players |
| [<img src="docs/screenshots/rune-rook/2026-12-31-01-chess.webp" width="280" alt="a chess game with stone statues in Rune & Rook">](rune-rook/) | [Rune & Rook](rune-rook/) | Wizard chess and checkers for two players |
| [<img src="docs/screenshots/scrap-salvo/2026-12-31-01-charging-a-shot.webp" width="280" alt="robots on hilly ground in Scrap Salvo">](scrap-salvo/) | [Scrap Salvo](scrap-salvo/) | An artillery game with scrap robots for two players and Board Arcade Pieces |
| [<img src="docs/screenshots/texas-holdem/2026-12-31-01-betting.webp" width="280" alt="a poker table with six seats in Texas Hold'em">](texas-holdem/) | [Texas Hold'em](texas-holdem/) | A play-chip poker table for two to six people, with private cards on phones |
| [<img src="docs/screenshots/twin-isle/2026-12-29-11-painted-tiles.webp" width="280" alt="four islands of painted tiles in Twin Isle">](twin-isle/) | [Twin Isle](twin-isle/) | A tile-drafting island game for two to four players on one screen |
| [<img src="docs/screenshots/wooden-trains/2026-12-31-11-small-motions.webp" width="280" alt="a wooden train set with roads and animals in Wooden Trains">](wooden-trains/) | [Wooden Trains](wooden-trains/) | A wooden train set for everybody at once: draw track and roads with a finger, and run trains and toy cars on them. In progress |

[More screenshots](docs/screenshots/README.md) show how the games grew.

Run each game's commands from its folder. Reef Pairs, Rune & Rook, Scrap Salvo and Twin Isle use the Web SDK and start with `npm ci`. 2048, Hex Isle, Pokémon TCG, Texas Hold'em and Wooden Trains use the Godot SDK and build with `build.sh`. Each README says which Piece Set Model the game needs. City Driver and Pixelorama put a program by other people on Board, and also build with `build.sh`. After a change in `scripts/`, run `bash scripts/test.sh`; it does not contact Board.
