# Phones

Board is the server. The Kotlin plugin inside the APK runs Ktor on Board's private address, port 8767. There is no cloud service and no phone app. The pattern comes from [Texas Hold'em](../../texas-holdem/), and so do its limits: plain HTTP on trusted home Wi-Fi, a private build, no distribution ([ADR 0001 there](../../texas-holdem/docs/adr/0001-serve-phones-from-board.md)).

## Joining

1. The QR code holds `http://<address>:8767/<code>/`. The code has 8 letters and digits that do not look alike, so the link can be typed. It stays the same after a restart.
2. The page asks which place the player has, and sends `sit:<place>`. The answer carries a random token in a cookie, HttpOnly and SameSite=Strict.
3. Every half second the page posts to `play` and gets the text for its own place. Every answer to a tap is that text too.

**The same phone again.** The cookie finds the place, also after a restart of the app.

**Another phone, or another address of Board.** Then the cookie is not there. A place with a player is given to a new phone only after two taps on **Let in** at that place on the table, where everybody sees it. The old token stops working. A request lapses 5 seconds after its phone went away. In the same way a player with open cards gets a phone in the middle of a game.

**A phone that is gone for good.** After 5 seconds without contact, the menu offers **Show my cards here** at that place.

**No network, or a port in use.** The start screen says so, the table can be played, and the server tries again every 3 seconds.

## Commands

A phone and the table send the same words, such as `path:<step>:<edge>`, `buy:<step>`, `action:<step>:<kind>`, `back:<seven>:0,2,0,1,0` or `yes:<offer>`.

- Every step of the turn has a number, and so has every offer, every answer and every 7. A command names the one it was made for. So several players can put cards back or answer at the same time, and of two taps for one step the first counts. The other gets 409.
- Every tap on a phone has a random name. The server remembers the last eight of a place, so a phone may send a tap again when no answer came.
- What the rules do not allow gets 422. On the table a refused tap says only "not possible now", never why.

## Who sees what

| | Table | Other phones | Own phone |
|---|---|---|---|
| Number of cards | yes | yes | yes |
| Which cards | only an open hand | no | yes |
| Where to build | where the island has room, paid for or not | no | what the hand can pay |
| Number of action cards, open Guards | yes | yes | yes |
| Which action cards, and points with Hidden Points | only of an open hand | no | yes |
| Played card, resource of a Seizure | yes | yes | yes |
| Cards of a Bounty | only for an open hand | no | yes |
| Hidden Points after the end | yes | yes | yes |
| Stolen card | only between two open hands | no | thief and victim |
| Offer of the player in turn | if a player has open cards | yes | yes |
| Another offer | if one of the two has open cards | no | its author and the player in turn |

`Table.boardView` and `Table.phoneView` write these texts, and nothing else leaves the plugin. `tests/SecretTest.kt` plays whole games. At every step it changes everything a viewer may not know, and fails if that viewer's text changes.

The order of the stack leaves the plugin in no text. A Bounty that asks for two of a resource when only one is left is refused, which tells its player so, as a look at the supply would.

What everybody at a real table can work out stays possible, such as what a harvest gave or that somebody who said yes has the cards.

## The page

One file without outside sources. A page on plain HTTP cannot ask the phone to stay awake, so it plays a tiny black, silent video that is part of the file. This has not been tried on a real iPhone or Android phone.
