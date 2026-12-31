# Texas Hold’em · family table

Two to six people share Board and use their phones to peek and bet. Play no-limit Texas Hold’em with play chips only. Every bet can be made on the player’s own phone or on Board. No internet, companion app, computer or physical pieces are needed during play.

[![The table with six seats, four shared cards and a pot of 260. A pink frame around the screen and four buttons show that it is the turn of Seat 3.](../docs/screenshots/texas-holdem/2026-12-31-01-betting.webp)](../docs/screenshots/texas-holdem/2026-12-31-01-betting.webp)

<p>
  <a href="../docs/screenshots/texas-holdem/2026-12-31-03-winner.webp"><img src="../docs/screenshots/texas-holdem/2026-12-31-03-winner.webp" width="72%" alt="The end of a hand: Seat 1 wins 3050 with a pair of aces, in large text on all four sides."></a>
  <a href="../docs/screenshots/texas-holdem/2026-12-31-02-hand-on-the-phone.webp"><img src="../docs/screenshots/texas-holdem/2026-12-31-02-hand-on-the-phone.webp" width="18.7%" alt="The phone of Seat 1 while its player peeks at two kings, with buttons to fold, call, raise or go all-in."></a>
</p>

[Date and version of these pictures](../docs/screenshots/README.md#texas-holdem)

**How to play:** scan the code on Board with a phone, start the table, and tap **Deal**. On the phone, hold **Hold to peek** to see your two cards. Bet there or on Board. [All steps](#playing-a-hand) are below.

**Trusted family Wi-Fi only.** This private debug build uses unencrypted HTTP on Board’s private IPv4 address, port 8766. Someone on the network could read cards, copy a seat cookie and bet for that seat, or change traffic. Use only a network and people you trust. Never expose the port to the internet or distribute the APK. See [the family-only exception](docs/adr/0001-serve-phones-from-board.md).

## Playing a hand

1. Scan the QR code in an ordinary browser. **Done** hides it. Tap **Join · Players** to reopen the same code and the list of players. A new browser gets a new seat if one is open. Tap **Add your name** on the phone to set a name of up to 12 characters, and **Rename** to change it at any time. Save it blank to go back to the seat number. Board shows the name with the seat number and color. Latin, Greek and Cyrillic letters, numbers and simple punctuation work; emoji and other scripts are refused because Board’s font cannot draw them. A name lasts as long as the seat: a rescan keeps it, leaving or **Close table** clears it.
2. Choose **Game night** (see below) or **Casual table**. Tap a setup field and type its total. The default is 1,000 per player, not 1,000 chips of each color. Board makes change automatically: 10 white ones, 8 red fives, 6 green twenty-fives and 8 black hundreds. Set whole-number blinds (default 5/10) with 1 ≤ small blind < big blind ≤ starting stack ≤ 1,000,000. **Start table** locks settings until **Close table**.
3. **Deal** includes present seats with chips. D is the dealer button, SB and BB are the automatic small and big blinds. Heads-up, the dealer posts the small blind and acts first before the flop. Hold to peek on your own phone.
4. On your turn, a frame in your seat color surrounds Board and names you on all four edges, your seat fills with that color, and your phone says **Your turn!** with the amount to call. Play on your phone or on Board: both offer the same choices, and the first one counts. A later tap does nothing, and a phone then says **Not counted**. Only your own phone can bet for your seat, but anyone at Board can operate its controls, for example for a player who is away. Fold, check or call as offered. **Bet** or **Raise** opens an editor: enter the total for this street, not the extra chips. Tap denominations to add to that total, then check the amount added and remaining stack before confirming. On the phone, tap the total to type it. **All-in** commits the rest of that stack. The phone asks again before you commit all your chips, and before you fold when checking is free. A short all-in may not reopen raising.
5. Reveal the flop, turn and river separately as betting finishes, even when everyone is all-in. If all but one fold, the hand pays out immediately. Otherwise Board compares the best five of seven at showdown, returns unmatched bets and pays each pot separately. Tied winners split the pot, with odd chips going clockwise from the dealer’s left. **View payouts** shows the breakdown.
   Until **End hand**, the winner’s color fills Board’s border, with their seat number, name and total in large text on all four sides. One total covers every pot they won. A split pot or different side-pot winners get one colored bar each, and a player who won only a side pot is marked as such. Returned unmatched bets never count as winnings. The winner’s phone says **You won** and the amount; other phones in the hand say who won.
6. Board turns over every winner’s two cards when the hand ends, even when everyone else folded. From the flop on, it names the hand and marks the five cards that count; with several winners, seat numbers on the shared cards show who uses which. Nobody else’s cards appear unless that live player approves a Show request on their own phone after river betting. **End hand** clears cards, not balances. With no chips left, choose between hands to **Refill** to the starting stack or **Stay out**, on your phone or by tapping the empty stack on Board. No automatic refill. **Deal** starts the next hand with a rotating button. Leaving on a phone gives up that seat and stack. To remove someone from Board at any time, even if their phone is gone, tap **Join · Players**, then **Remove** beside their name, and confirm. During a hand they fold: chips already bet stay in the pot and the rest of their stack leaves the game. Their phone says **You were removed**; scanning again joins as a new player. If anything at the table changes while the prompt is open, it closes and removes nobody. Closing the table or exiting loses the whole game.

### Game night

A game night has an end and a final ranking. The casual table has neither: its blinds never change and refills are unlimited. Everything above applies to both, except:

- **Players.** Everyone seated at the first deal plays. Nobody can join after that, because a late full stack would be unfair and a player who is out could come back with fresh chips. A rescan on the same phone still recovers its seat.
- **Blinds** go up after a number of minutes chosen at setup (1 to 120, default 15). The levels are the starting blinds times 1, 2, 3, 5, 8, 12, 20, 30, 50, 80, 120 and so on. From 5/10 that is 10/20, 15/30, 25/50, 40/80, 60/120, 100/200. They stop rising once one big blind is worth every chip that six players could hold. New blinds always start with the next hand. If a hand outlasts several levels, the next hand uses the level the clock has reached.
- **The clock** runs from **Deal** to **End hand**. It waits before the first deal, between hands, and while the app is paused or Board sleeps, so a break costs nothing. Board counts only the time between its own refreshes, and ignores any gap over two seconds.
- **Away players** are dealt in and pay blinds. Anyone at Board can act for them. Otherwise a player could wait for the others to go out, and the night might never end.
- **Refill.** A player with no chips gets one refill of the starting stack, or goes out. **Deal** waits for the choice, which the player can make on their phone and anyone can make at Board. With the refill used, the next loss of all chips means out.
- **Ranking** follows the order in which players went out. Players who lose their last chips in the same hand rank by the chips they started it with, even if they decline the refill later. Equal chips share the place. Board shows no place while an open choice could still change it. Leaving or being removed counts as going out at that moment, and removes those chips.
- **The end** comes when one player is left. Between hands, **Stop game night** ends it early after a confirmation: players still in rank by their chips, and a player with an open refill choice counts as out. **New game night** keeps the players and settings and opens the table to newcomers until its first deal.

In simulated six-player nights with the default settings, half ended within about three hours, and nine in ten within about four. With 10 minutes per level, half ended within about two hours and twenty minutes.

### Motion and sound

Cards, bets and winnings move between the seats and the pot, and each action has a short sound. A bet from a phone looks and sounds the same as one from Board. Motion only shows a change that already happened: a tap ends it. Board ignores taps for just under half a second after each change, so that a late tap cannot act for the next player. A result waits until the last chips or card arrive, less than half a second for one card. Nothing is replayed after a pause, when Board misses part of a hand, or when a new table opens.

The speaker button beside **Join · Players** turns sound off and on. Board remembers the choice. `sound.gd` makes the sounds when the app starts, so there are no audio files. `motion.gd` decides what moves and when; `family.gd` draws it.

## Build on this Mac

Use Godot 4.6.3 and its matching Android export templates, Temurin 17, and the Android SDK paths in `build.sh`. The Gradle template compiles against installed API 36 and Build Tools 36.1.0; the exporter also uses Build Tools 35.0.1. `prepare.sh` pins the installed NDK 28.1.13356709 and copies the private Board Godot SDK 1.0.0-beta.1 from `../sdk/` and Arcade 1.4.2 from `scrap-salvo/public/model.tflite` in the main checkout, also when run in a worktree. The SDK zip is committed. Keep the Arcade model, the extracted addon, and generated files out of git.

From `texas-holdem/`:

```sh
bash build.sh family-test
bash build.sh family
```

The first build needs internet for Gradle dependencies. Tests use `agent-browser` with two isolated Chromium sessions on loopback. The family APK is `build/family-v15-debug.apk` (version 15). It updates the private test package in place but uses a separate table code, cookie and hand state. The debug signing key stays in the ignored `build/home/` directory; keep it for updates. An APK build stops if that key is missing or is another one, and prints how to copy it into a worktree. `android/build/` is a generated copy of the template, not the source of the server. Ktor CIO and ZXing run inside the APK.

## Family hardware check

Only after approval, from this directory:

```sh
../scripts/board-install build/family-v15-debug.apk fun.boardtable.symbols
```

1. Put Board and two phones on the same non-isolated home Wi-Fi. Try without internet or mobile data. Scan the single code in two browsers. Check that the seat numbers and colors match Board. Set the same name on both phones and check that Board still tells them apart by number and color. Rename one, and check that an emoji is refused.
2. Dismiss the code, check the setup totals, tap **Start table** and **Deal** on Board. Hold **Hold to peek** on each phone. The pairs should differ. Release, switch apps or close the tab; rescan in the same browser profile and check that the same seat, name and cards return hidden.
3. Call and check through one hand. On each turn, read the frame from every side of the table, and check that only the acting player’s phone says it is their turn and has betting buttons. Play a second hand from the phones only. Check, call, raise and fold, and check that Board moves and sounds the same. Tap Board and phone together and check that only one bet counts. Open **Raise** on Board, act on the phone and check that the panel closes. Open **Raise** and check that the frame stays visible. Reveal the flop, turn and river separately. New or absent seats at Deal wait until the next hand. A disconnected seat is reserved, but counts as away after four seconds without contact.
4. Check that the winner, amount and winning cards read from every side, then tap a losing live seat after the river. Only its phone can choose **Show cards** or **Keep private**. Confirm one pair and verify that the other stays private. **End hand** clears cards and pending requests, not seats. Phones can **Leave table** between hands. Join that seat from another browser and check that the old name is gone.
5. Listen to a full hand at the volume you play at. Every sound should be clear but not harsh, and motion should stay smooth. Tap the speaker button and check that Board goes silent, then restart the app and check that it stays silent.
6. Play an all-in hand. Check that the winner receives the pot, then try staying out and refilling a busted seat. Tap **Close table** and confirm. Old links must stop working and a fresh code must appear. **Exit** quits the app; restarting also forgets the table.
7. Start a game night with 1 minute per level. Check that new blinds are announced with the next hand, that the clock stands still between hands and while Board sleeps, and that the final ranking reads from every side. Check that no button or text sits under Board’s own settings button at the top right. Tap that button during a hand: Board’s menu must open and the game must rest. **Resume** goes on with the hand, and exiting from the menu quits the app.

If the hosting screen reports an error, check that Board has one private IPv4 address. Use **Exit** or wait for the 30-second failure timeout.

## Archived diagnostics (not required for family play)

Run `bash build.sh setup` for the setup diagnostic only, or `bash build.sh keys` to also build its follow-up verification update. Keep the original symbol APK and its signing key. Neither update requests INTERNET or starts the phone service. They check a non-exportable Android Keystore P-256 signing key and initialize a server-mode JSSE engine; they do not establish guest trust or issue a certificate.

After separate installation approvals, update in place without uninstalling or clearing data:

1. `build/key-setup-v4-debug.apk` (version code 4): expect **Setup PASS: Key created** for a new key or **Setup PASS: Same key** for a recorded key. Save both lines of the public SHA-256 fingerprint. Reopening should report **Setup PASS: Same key**.
2. `build/key-verify-v6-debug.apk` (version code 6): expect **Verify PASS: Same key** with both lines unchanged. A missing key, missing saved fingerprint or mismatch must fail. Stop on any failure; do not reset the app to make it pass.

For the independent RSA comparison, `bash build.sh rsa` produces `build/rsa-comparison-v5-debug.apk` (version code 5). It uses only a separate Android Keystore RSA-2048 alias. **RSA-2048 PASS** means the app signed and verified a challenge and initialized a server-mode TLS engine. It does not verify EC key persistence or phone trust. Do not install without approval.

Tap **Exit** at the bottom of the key check screen or wait for automatic exit after 60 seconds. On failure, report only the stage, category and Android error number shown (or `n/a` when unavailable). The `BoardKeyCheck` log tag carries the same diagnostic, never the fingerprint. A key without a recorded fingerprint is left untouched and the check fails.

The HTTPS test in `bash build.sh test` uses a temporary in-memory test identity on loopback only. The original symbol build has a lower version code; keeping the APK does not guarantee an in-place downgrade.

## Original symbol-only test (port 8765)

Only after approval, use the paired Board Connect CLI from this directory:

```sh
board-connect install build/symbols-debug.apk --launch
```

1. Start the app offline on Board with both phones on the same non-isolated Wi-Fi. Keep Wi-Fi on, but disconnect internet and disable mobile data. No Mac service is needed. Touch Board and check for **Touch detected**.
2. Scan the one code with two fresh browsers. Verify distinct numbered seats and colors. Hold to see different symbols, release to hide, then switch apps during a hold and return hidden.
3. Close a tab and rescan in the same browser profile. The seat and symbol should return. **Leave table** frees a seat. Quit and relaunch the app to reset all seats and invalidate the old code.

If the code fails to appear, a phone cannot connect, or a seat changes unexpectedly, stop and report the exact symptom. The app requires one private IPv4 address. Do not change network settings.
