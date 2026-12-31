# Scrap Salvo

An artillery game for two players and Board Arcade Pieces. Each player has two scrap robots, and shots blow holes in the ground.

[![Three of the four robots on hilly ground with three craters. It is the turn of Rivet, a mint robot, whose player holds Fire at 60 percent. Each player has a row of controls below.](../docs/screenshots/scrap-salvo/2026-12-31-01-charging-a-shot.webp)](../docs/screenshots/scrap-salvo/2026-12-31-01-charging-a-shot.webp)

[Date and version of this picture](../docs/screenshots/README.md#scrap-salvo)

**How to play:** take turns. Walk, jump once and aim, then hold Fire to charge a shot and release it. The walk bar and the jump reset each turn. A shot or a fatal fall ends the turn once everyone lands. The last squad standing wins.

## Browser

Run these from `scrap-salvo/`:

```sh
npm ci
npm test
npm run dev
```

In a browser, hold either end of Move, drag along Aim, tap Jump, and hold then release Fire. Only the lit side can act.

## Board package

Download [Board Arcade v1.4.2](https://dev.board.fun/downloads#models) and copy it to `public/model.tflite`. The model stays out of git. `npm run pack` checks its SHA-256 before building `scrap-salvo.webapp.zip`. The package ID is `fun.scrapsalvo.game`.

Slide an Arcade Piece left or right on Move. Center it or lift it to stop. Rotate a Piece on Aim or tap the label under Aim to switch to the slide arc. The pads work independently, so you can use the same Piece for both. Hold Fire with a finger and release to shoot, even with no Pieces on the pads. Leave any Pieces already on the pads in place while charging. Losing one or pausing cancels the shot. Use a finger for Jump and Replay.

## Hardware verification pending

The browser and synthetic frames cannot verify simultaneous tracking of four physical Pieces plus a finger, orientation calibration, contact loss, pause/resume, or the full match and Replay on Board. Check those on a device before relying on rotation.
