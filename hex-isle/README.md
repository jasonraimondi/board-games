# Hex Isle

An island settlement game for three or four people around Board. Collect resources from the tiles, trade, and build paths, outposts and towns. Ten points win.

[![The table with four players and no phones: the island in the middle, a place with cards and costs in each corner, and strips along all four sides that say it is the turn of White.](../docs/screenshots/hex-isle/2026-12-30-09-open-action-cards.webp)](../docs/screenshots/hex-isle/2026-12-30-09-open-action-cards.webp)

<p>
  <a href="../docs/screenshots/hex-isle/2026-12-30-07-trading.webp"><img src="../docs/screenshots/hex-isle/2026-12-30-07-trading.webp" width="49%" alt="The table above four phones. White has offered a trade, and each phone shows the hand of its player and an answer."></a>
  <a href="../docs/screenshots/hex-isle/2026-12-30-08-action-cards.webp"><img src="../docs/screenshots/hex-isle/2026-12-30-08-action-cards.webp" width="49%" alt="The table above four phones. White has played a Seizure and names a resource on the phone."></a>
</p>

[More pictures, and how the game grew](../docs/screenshots/README.md#hex-isle)

Plain colors and simple shapes, no artwork. A player with a phone has a secret hand, and a player without one keeps open cards on the table. Both kinds can play in the same game, and no phone is needed.

- [Rules](RULES.md): the board, pieces, turn structure and scoring, checked against a printed rulebook, and where this game differs
- [Phones](docs/phone-join.md): how they join, what each viewer gets, and how a phone gets its place back
- [Why the rules and the server are Kotlin](docs/adr/0001-rules-and-server-in-kotlin.md)

Godot draws the table and takes its touches. The rules and the server for the phones are Kotlin, in an Android plugin.

## How to play

1. Three or four players tap a place at the table, or scan the code and choose a place on the phone. Then somebody taps Start. Each game has a new island, and the game picks who begins.
2. In the start round, every player builds an outpost and a path, and then the same in reverse order.
3. In a turn, tap **Roll the dice**. Everyone's harvest shows as +1, +2 on their cards.
4. Gold marks on the island show where the player can build and pay now. **Tap a mark to choose it, and tap it again to build.** A tap elsewhere chooses something else, so a wrong tap costs nothing. The bandit, robbing, a new game and End turn work the same way.
5. To trade with the supply, tap the card to give, then the card to get, then **Trade**. Each card shows its rate; ports make it better.
6. To trade with players, tap **Offer**, the cards to give, **Next**, the cards to get, then **Offer it**. The others say yes or no, or make another offer. The player whose turn it is taps one answer twice to trade with that player.
7. After a 7, each player with more than 7 cards taps the cards to put back. All of them can do so at once.
8. For 1 wool, 1 grain and 1 ore you can buy an action card: see below.
9. The strips along all four sides say whose turn it is and the next step, in that player's color. Ten points in the own turn win. The final island stays in view until someone taps New game twice.

Each resource has a color and a symbol, the same on tiles, cards, costs and ports. Numbers and port rates stand twice, head to foot, so both long sides read them upright.

The game in progress survives closing the app. **Menu** at the lower left has New game and Exit.

## Action cards

One card can be played in each own turn, also before the roll, but not in the turn it was bought. A Hidden Point is never played: it counts for its owner and shows itself when it wins, or at the end.

- **On a phone:** tap **Action cards**. There you see your cards, buy one, and tap **Play** twice. Then follow the card on the phone: tap a tile, two places for paths, two cards, or a resource.
- **On the table with open cards:** tap **Cards** at your place, then **Buy**, or a card with a gold frame, each twice. **Back** leads to the resources. For a Bounty, tap two cards and then **Take**. For a Seizure, tap a resource twice.
- **On the table with a phone:** **Buy card** works there too, and the new card shows on the phone alone. The bandit, the free paths and the resource of a Seizure can also be tapped on the table.

The table names the card that was played, for the whole turn, and shows a shield with the open Guards of each player. The shield with a gold frame has Largest Guard.

## Phones

A player with a phone can do everything for their own seat there or on the table, and the first tap counts. Six things are on the phone alone, because they would show the hand: putting cards back, trading with the supply, making an offer or another offer, saying yes, playing an action card, and choosing the cards of a Bounty. The table shows how many cards a secret hand has, and nothing about which.

Phones need the same Wi-Fi as Board. The code stands on the start screen and in **Menu**. A phone that was locked or reloaded comes back by itself, also after the app was closed.

A phone that lost its place, or a new one, scans the code and chooses the place. Somebody then taps **Let in** twice at that place on the table. If a phone is gone for good, open **Menu** and tap **Show my cards here** twice at that place: the hand then lies open and the game goes on.

## Left out for now

The island for beginners.

## Build on this Mac

Use Godot 4.6.3 with its Android export templates, Temurin 17, and the Android SDK paths in `build.sh`.

```sh
bash build.sh test               # the rules, 400 whole games, the server, secrets, and play by simulated touch
bash build.sh browsers <folder>  # four phones in browsers and the table play a game; needs agent-browser
bash build.sh play               # a window; click with the mouse to tap
bash build.sh pictures <folder>  # saves pictures of games with four and three players
bash build.sh apk                # build/hex-isle-debug.apk, and checks its signer
```

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout. The SDK reads no touches without a model, although this game uses only fingers. On the Mac the tests and the window start the same Kotlin rules beside Godot, so there is no second copy of them. The first Gradle run needs internet, or a copy of `build/home/gradle/` from another checkout.

**Signing key.** `build.sh apk` works only with the one key that all Godot games share. If it is missing here, the script stops and prints the command that copies it.

## Install

Only after approval: `scripts/board-install hex-isle/build/hex-isle-debug.apk fun.boardtable.hexisle` from the repository's folder. The version without phones has run on Board; this one has not. Its saved game stays on Board, unread, and this version starts with a new table. A game of the version with phones and without action cards goes on, with a full stack of cards.

## Files

| File | Contents |
|---|---|
| `native/src/Game.kt`, `Island.kt` | The rules, and the shape of the island |
| `native/src/Table.kt` | Places, phones, commands, and what each viewer may see |
| `native/src/Server.kt`, `Host.kt`, `HexPlugin.kt` | The phone server, Board's address and the saved game, and the plugin for Godot |
| `phone/index.html` | The whole phone page |
| `view.gd` | What the table knows about the game |
| `main.gd` | Touches, the strips along the sides, the dice, Board's menu |
| `island.gd` | The island, its pieces, and the places that can be tapped |
| `seat.gd` | One player's place: cards, costs and buttons |
| `overlay.gd` | The box for the start and the menu |
| `paint.gd` | Colors, text and boxes |
| `tests/mac_table.gd`, `MacTable.kt` | The Kotlin part on the Mac, in place of the Android plugin |
| `tests/Bot.kt` | A simple player that plays whole games in the tests |
| `tests/SecretTest.kt` | Looks for clues to a secret hand in everything the table and the phones get |

The typeface is Roboto, under the license in `font/OFL.txt`.
