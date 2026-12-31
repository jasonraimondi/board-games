# Reef Pairs

A memory game with sea creatures, for one or two players on one screen.

[![A game for two players: twenty cards, ten of them matched, two just turned over, and the rest face down with a shell. Player 1 has 2 pairs and the turn, Player 2 has 3.](../docs/screenshots/reef-pairs/2026-12-31-01-two-players.webp)](../docs/screenshots/reef-pairs/2026-12-31-01-two-players.webp)

[Date and version of this picture](../docs/screenshots/README.md#reef-pairs)

**How to play:** turn over two cards at a time and find the 10 pairs. One player tries to need as few moves as possible. With two players, the highlighted one takes the turn: a match earns a point and another turn, and a miss passes play. **Settings** sets how long two cards that do not match stay open.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. Click, tap, or focus a card and press Enter or Space. `npm test` checks the game rules. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models) for the Pieces you have. Save it as `public/model.tflite`. This file is ignored by Git and is required even for finger input.
2. Run `npm run pack`. Keep the generated `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./reef-pairs.webapp.zip --launch`.
4. Tap a shell or slide a recognized Piece onto it and lift to flip the highlighted card. Use a finger for the menus. The game uses the same rules for all recognized Piece types.
