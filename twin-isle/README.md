# Twin Isle

A tile-drafting island game for two to four players on one screen. Tap a corner to sit there, choose the island size and the bonuses, then tap **Start**. Both long sides have the same controls. [`RULES.md`](RULES.md) has the full rules.

The banners on both long sides wear the active player's color and symbol. They name the player, the one next step, and who comes after.

Two things go on at once, and they look different. **Filled with color** means the one player who picks: the row, the banner and that player's tray, and only these move. **Outlined in color** means free to place: every player who still has a tile sees it on a light tray that says "Place your tile", beside a lit island. A corner goes dark only when its player has nothing to do.

| Banner | The table waits for | Lit |
|---|---|---|
| Picks next | that player's own tile on their island | their filled tray, with a pulsing ring on the tile; the row has only an outline |
| Last round: Place your tile | everyone who still has a tile, listed in the banner | the outlined corners |
| Pick a tile | a tap on an open tile, or the player's Arcade Piece at rest on it | the row of tiles, with an arrow in the corner |
| Picked! | nothing: the turn ends after 2 seconds, or another tap changes the pick | the picked tile, with a line that runs out around it |
| Tap Done | a tap, only after placing in the last round | a button beside the placed tile |
| No room, last round | nothing: the tile goes away after 4 seconds | the tile, with the same line |

A tile that is placed early can still be moved until that player's own turn ends. `src/guide.ts` holds all of these words, and `src/app.ts` the two times.

The speaker button turns the sound off and on. `src/sound.ts` makes the sounds, so there are no audio files. A browser plays them only after the first touch.

## Arcade Pieces

**Pick with** on the start screen has two choices, Fingers and Arcade Pieces. With Arcade Pieces:

- **Taking a Piece:** each player puts any Piece in the ring at their corner. After 0.6 seconds at rest it is theirs, and they are seated. The player takes the color and the name of the Piece: Purple, Orange, Pink or Yellow. `colorNames` in `src/colors.ts` holds these names. The symbol belongs to the corner and stays, so nobody depends on color alone. On the start screen a Piece put in another corner takes its player along.
- **One player per color:** a second Piece of a color is refused at its ring, and so is a Piece that the game does not know. During a match a player whose Piece is away can take another one of their own color or of a free color.
- **Which Piece has which color:** Board reports only a number. `arcadeColors` in `src/colors.ts` holds the color for each number, as read on Board. `npm run pack` stops while it is empty.
- **Picking:** the Piece picks an open tile after 0.8 seconds at rest on it. At rest means within 24 pixels (7 mm). A tile reaches 104 pixels to each side and 72 up and down from its middle. The usual 2 seconds to change the pick follow, and moving the Piece to another tile changes it.
- **Afterwards** the Piece goes home to its ring, and the player's symbol on the screen marks the tile. The printed game leaves the pawn on the tile. Here a Piece would hide the whole tile, the next column moves over after each round, and two players would need two Pieces each. A Piece left on the row or on an island gets a sign that asks its player to take it back.
- **What never picks:** another player's Piece, an unknown Piece, a lifted or lost Piece, one that stood on the row before the pick opened, and a finger while the player's Piece is in use.
- **Without a Piece:** a player can tap a corner to sit, gets a free color, and gives it up on the start screen when someone brings a Piece of that color. A player who never took a Piece, or whose Piece Board has not seen for 3 seconds, can tap a tile. A new Piece in the ring then becomes theirs.

Amber's ring stands further from the corner than the others, over the edge of the island, because Board draws its settings button there.

Placing tiles is always done with a finger. `src/pieces.ts` holds the times and distances.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. `npm test` checks the rules, the touch handling, the layout and the words for each step. Add `?fixture=four` to the URL to open a fixed position from `src/fixtures.ts`. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download the Arcade [Piece Set Model](https://dev.board.fun/downloads#models), v1.4.2. Save it as `public/model.tflite`. This file is ignored by Git. `arcade.sha256` holds its checksum, and packing stops when the file is another one.
2. Run `npm run pack`. It checks the model, builds the app and writes `twin-isle.webapp.zip`. Keep `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./twin-isle.webapp.zip --launch`.
