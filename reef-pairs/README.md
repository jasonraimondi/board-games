# Reef Pairs

Find 10 matching sea creatures in as few moves as possible, or play head-to-head on one screen. In two-player mode the highlighted player takes the turn. A match earns a point and another turn; a miss passes play.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. Click, tap, or focus a card and press Enter or Space. `npm test` checks the game rules. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models) for the Pieces you have. Save it as `public/model.tflite`. This file is ignored by Git and is required even for finger input.
2. Run `npm run pack`. Keep the generated `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./reef-pairs.webapp.zip --launch`.
4. Tap a shell or slide a recognized Piece onto it and lift to flip the highlighted card. Use a finger for the menus. The game uses the same rules for all recognized Piece types.
