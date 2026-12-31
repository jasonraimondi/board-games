# Hex Isle

An island settlement game for three or four people around Board. This is the first playable prototype: plain colors and simple shapes, no artwork, and every player's cards lie open on the table. Private hands on phones come later.

- [Rules](RULES.md): the board, pieces, turn structure and scoring. They are not checked against a printed rulebook.
- [Phone join by QR code](docs/phone-join.md): how Texas Hold'em does it, what to reuse and what must change

It is a Godot game in GDScript alone.

## How to play

1. Three or four players tap a place at the table, then Start. Each game has a new island, and the game picks who begins.
2. In the start round, every player builds an outpost and a path, and then the same in reverse order.
3. In a turn, tap **Roll the dice**. Everyone's harvest shows as +1, +2 on their cards.
4. Gold marks on the island show where the player can build and pay now. **Tap a mark to choose it, and tap it again to build.** A tap elsewhere chooses something else, so a wrong tap costs nothing. The bandit, robbing, a new game and End turn work the same way.
5. To trade with the supply, tap the card to give, then the card to get, then **Trade**. Each card shows its rate; ports make it better.
6. After a 7, each player with more than 7 cards taps the cards to put back. All of them can do so at once.
7. The strips along all four sides say whose turn it is and the next step, in that player's color. Ten points in the own turn win. The final island stays in view until someone taps New game twice.

Each resource has a color and a symbol, the same on tiles, cards, costs and ports. Numbers and port rates stand twice, head to foot, so both long sides read them upright.

The game in progress survives closing the app. **Menu** at the lower left has New game and Exit.

## Left out for now

Action cards, trades between players, Largest Guard, and phones. Longest Route is in.

## Build on this Mac

Use Godot 4.6.3 with its Android export templates, Temurin 17, and the Android SDK paths in `build.sh`.

```sh
bash build.sh test               # the rules, 400 whole games, and play by simulated touch
bash build.sh play               # a window; click with the mouse to tap
bash build.sh pictures <folder>  # saves pictures of games with four and three players
bash build.sh apk                # build/hex-isle-debug.apk, and checks its signer
```

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout. The SDK reads no touches without a model, although this game uses only fingers. The first Gradle run needs internet, or a copy of `build/home/gradle/` from another checkout.

**Signing key.** `build.sh apk` works only with the one key that all Godot games share. If it is missing here, the script stops and prints the command that copies it.

## Install

Only after approval: `scripts/board-install hex-isle/build/hex-isle-debug.apk fun.boardtable.hexisle` from the repository's folder. The first version, `play a first island`, has run on Board; the later look has not.

## Files

| File | Contents |
|---|---|
| `rules.gd` | The rules, without anything on the screen |
| `main.gd` | Touches, the strips along the sides, the dice, Board's menu |
| `island.gd` | The island, its pieces, and the places that can be tapped |
| `seat.gd` | One player's place: cards, costs and buttons |
| `overlay.gd` | The box for the start and the menu |
| `saved.gd`, `paint.gd` | The saved game, and colors, text and boxes |
| `tests/bot.gd` | A simple player that plays whole games in the tests |

The typeface is Roboto, under the license in `font/OFL.txt`.
