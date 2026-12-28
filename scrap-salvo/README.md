# Scrap Salvo

A two-player artillery game for Board Arcade. Run the commands below from `scrap-salvo/`.

```sh
npm ci
npm test
npm run dev
```

In a browser, hold either end of Move, drag along Aim, tap Jump, and hold then release Fire. Only the lit side can act. The walk bar and one jump reset each turn. A shot or a fatal fall ends the turn once everyone lands. The last squad standing wins.

## Board package

Download [Board Arcade v1.4.2](https://dev.board.fun/downloads#models) and copy it to `public/model.tflite`. The model stays out of git. `npm run pack` checks its SHA-256 before building `scrap-salvo.webapp.zip`. The package ID is `fun.scrapsalvo.game`.

Slide an Arcade Piece left or right on Move. Center it or lift it to stop. Rotate a Piece on Aim or tap the label under Aim to switch to the slide arc. The pads work independently, so you can use the same Piece for both. Hold Fire with a finger and release to shoot, even with no Pieces on the pads. Leave any Pieces already on the pads in place while charging. Losing one or pausing cancels the shot. Use a finger for Jump and Replay.

## Hardware verification pending

The browser and synthetic frames cannot verify simultaneous tracking of four physical Pieces plus a finger, orientation calibration, contact loss, pause/resume, or the full match and Replay on Board. Check those on a device before relying on rotation.
