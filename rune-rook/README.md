# Rune & Rook

Wizard chess and checkers for two players on one screen. The statues walk to their squares and smash whatever they capture.

[![Chess in the middle of a game: dark and light stone statues on a green and sand board. A light bishop is chosen, and glowing dots mark the squares it can go to.](../docs/screenshots/rune-rook/2026-12-31-01-chess.webp)](../docs/screenshots/rune-rook/2026-12-31-01-chess.webp)

<p>
  <a href="../docs/screenshots/rune-rook/2026-12-31-02-checkers.webp"><img src="../docs/screenshots/rune-rook/2026-12-31-02-checkers.webp" width="49%" alt="Checkers on the same board, with round stones that carry a rune. It is the turn of the dark side."></a>
</p>

[Date and version of these pictures](../docs/screenshots/README.md#rune--rook)

**How to play:** tap a statue, then a glowing square. Switch games with the Chess and Checkers buttons.

## Rules

Chess has castling, en passant, promotion, check, checkmate and stalemate. The game also ends in a draw on the third repeat of a position, after fifty moves each without a capture or pawn move, or when neither side has enough pieces left.

Checkers follows the American rules. Obsidian, the dark side, moves first. Captures are mandatory, a stone must finish its chain of jumps, and being crowned ends the turn. A side with no moves loses. Forty moves each without a capture or an advance is a draw.

## Browser

Use Node 24 or newer. Run `npm ci`, then `npm run dev` and open the local URL Vite prints. Click or tap a statue, then a glowing square. `npm test` checks the rules of both games. `npm run build` produces a static site in `dist/` with relative asset URLs.

## Board

1. Download a [Piece Set Model](https://dev.board.fun/downloads#models) for the Pieces you have. Save it as `public/model.tflite`. This file is ignored by Git and is required even for finger input.
2. Run `npm run pack`. Keep `board.config.json` so future builds use the same app ID.
3. Pair a retail Board using [Board Connect](https://docs.dev.board.fun/tools/board-connect). With the CLI, run `board-connect pair`, check `board-connect capabilities` for web app support, then run `board-connect install ./rune-rook.webapp.zip --launch`.
4. Tap the squares with a finger, or lift a recognized Piece from a statue's square and then from its destination. Use a finger for the menus. All recognized Piece types work the same way.
