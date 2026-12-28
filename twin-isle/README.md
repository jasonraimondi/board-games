# Twin Isle

A tile-drafting island game for two to four players on one screen. It opens on a two-player game. Either Menu button starts a new one with two, three or four players, or with 7×7 islands for two. [`RULES.md`](RULES.md) has the full rules.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. `npm test` checks the rules, the touch handling and the layout. Add `?fixture=four` to the URL to open a fixed position from `src/fixtures.ts`. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models). Save it as `public/model.tflite`. This file is ignored by Git and is required even though the game uses only fingers.
2. Run `npm run pack`. It builds the app and writes `twin-isle.webapp.zip`. Keep `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./twin-isle.webapp.zip --launch`.
