# Board games

Games for [Board](https://board.fun). Each folder is a separate app with its own dependencies, tests and app ID.

| Game | Folder | What it is |
|---|---|---|
| 2048 | [`2048/`](2048/) | The number puzzle for one player, steered by swipes |
| City Driver | [`city-driver/`](city-driver/) | The Board part of a driving game for one player. The engine and the game file are not included |
| Hex Isle | [`hex-isle/`](hex-isle/) | An island settlement game for three or four people. A first table prototype with open cards; phones come later |
| Pixelorama | [`pixelorama/`](pixelorama/) | A pixel art editor by Orama Interactive, made ready for Board. A script fetches the editor itself |
| Pokémon TCG | [`pokemon-tcg/`](pokemon-tcg/) | The 1999 card game for two, with private hands on phones. Private home use only. In progress |
| Reef Pairs | [`reef-pairs/`](reef-pairs/) | A matching game for one or two players |
| Rune & Rook | [`rune-rook/`](rune-rook/) | Wizard chess and checkers for two players |
| Scrap Salvo | [`scrap-salvo/`](scrap-salvo/) | A two-player artillery game for Board Arcade Pieces |
| Texas Hold'em | [`texas-holdem/`](texas-holdem/) | A play-chip poker table for two to six people, with private cards on phones |
| Twin Isle | [`twin-isle/`](twin-isle/) | A tile-drafting island game for two to four players on one screen |
| Wooden Trains | [`wooden-trains/`](wooden-trains/) | A wooden train set: draw track with a finger and run a train on it. In progress |

Run each game's commands from its folder. Reef Pairs, Rune & Rook, Scrap Salvo and Twin Isle use the Web SDK and start with `npm ci`. 2048, Hex Isle, Pokémon TCG, Texas Hold'em and Wooden Trains use the Godot SDK and build with `build.sh`. Each README says which Piece Set Model the game needs. After a change in `scripts/`, run `bash scripts/test.sh`; it does not contact Board.
