# Twin Isle

A tile-drafting island game for two to four players on one screen. The tiles, placement rules and scoring are built and tested. There is nothing to play yet: the app shows only its name. `npm run pack` fails until the app uses the Board SDK. [`RULES.md`](RULES.md) has the full rules.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. `npm test` checks the tiles, placement and scoring. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models). Save it as `public/model.tflite`. This file is ignored by Git and is required even though the game uses only fingers.
2. Run `npm run pack`. Keep `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./twin-isle.webapp.zip --launch`.
