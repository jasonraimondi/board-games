# Twin Isle

A tile-drafting island game for two to four players on one screen. Tap a corner to sit there, choose the island size and the bonuses, then tap **Start**. Both long sides have the same controls. [`RULES.md`](RULES.md) has the full rules.

The lit corner with the large pawn is the player to act. Its tray names the next step, and the thing to touch has a pulsing gold ring. The banner on each side says who the table is waiting for. Waiting players can already place their own tile. `src/guide.ts` holds all of these words.

The speaker button turns the sound off and on. `src/sound.ts` makes the sounds, so there are no audio files. A browser plays them only after the first touch.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. `npm test` checks the rules, the touch handling, the layout and the words for each step. Add `?fixture=four` to the URL to open a fixed position from `src/fixtures.ts`. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models). Save it as `public/model.tflite`. This file is ignored by Git and is required even though the game uses only fingers.
2. Run `npm run pack`. It builds the app and writes `twin-isle.webapp.zip`. Keep `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./twin-isle.webapp.zip --launch`.
