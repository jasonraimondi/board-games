# Phone join by QR code

How Texas Hold'em lets phones join by QR code, and what Hex Isle needs to change to reuse it. Based on reading the code at `58c47bf`; nothing was run on Board. File paths are relative to [`texas-holdem/`](../../texas-holdem/) unless they start with another folder.

## How it works

Board is the server. There is no cloud service, phone app or WebSocket. A Kotlin plugin inside the Godot APK runs Ktor CIO on Board's private IPv4 address, port 8766, and ZXing draws the QR code.

1. **Host.** On start, `family.gd:73` passes the phone page's HTML to `openFamily` (`SymbolPlugin.kt:145`). The plugin finds the one site-local IPv4 address and starts `FamilyServer`. It fails if there is not exactly one such address.
2. **QR.** The code holds `http://<board-ip>:8766/family/<code>/`, where `<code>` is 24 random bytes (`Table.kt:8`). It is one code per table, not per seat. `familyQr()` returns 512×512 grayscale bytes that Godot turns into a texture (`family.gd:89`).
3. **Join.** The page loads and POSTs `join`. `Seats.identify` (`Seats.kt:31`) gives the lowest free seat of six and a random token, returned as an HttpOnly, SameSite=Strict cookie scoped to the table URL. A full table gives 409.
4. **Reconnect.** Same browser, same cookie, same seat. An unknown cookie gets 403, a removed one 410 (and may rejoin as a new player).
5. **Sync.** The phone POSTs `status` 400 ms after each answer (`family.html:425`) and gets JSON for its seat only. Board polls the plugin in-process every 200 ms (`family.gd:_refresh`). A seat with no contact for 4 s counts as away but stays reserved.
6. **Secrets.** Hole cards are not in the status JSON. Only a `peek` POST returns them, while the player holds the button.
7. **Actions.** The phone POSTs `act` with a short text command and the revision it saw. The server adds the seat number from the cookie, so a phone cannot act for another seat. An old revision gets 409, an illegal move 422. A repeat of the last accepted command and revision succeeds without acting twice (`FamilyTable.kt:176`), so the phone can safely resend for 6 s.
8. **Close.** A new table code and empty state; old links get 404. State is only in memory, so a restart loses the table.

Request guards (`SymbolServer.kt:12`): exact Host, matching Origin on POST, no-store, no framing. Bodies are read up to 256 bytes. All table access is under one lock.

## What carries over

| Piece | For Hex Isle |
|---|---|
| `Seats.kt` | Nearly as is. The seat limit of six is hard-coded and must be 4 |
| `FamilyServer.kt` | The routing, cookies and QR carry over. The constructor and `close` are tied to `FamilyTable` and `Holdem` |
| `localRequests`, `nonce` | As is |
| `SymbolPlugin.kt` | Only address lookup, open, QR, board, action and shutdown. Leave out the key probes and the version-code gate, which once shipped a build that could not host |
| `family.html` | `post`, `sync`, resend, naming, removed/closed/full states. The poker panels are not reusable |
| `family.gd` | Polling, QR texture and join panel as patterns |
| `prepare.sh`, `build.sh`, `table.gradle` | Copy and trim. Needs its own package ID, plugin name and signing key handling |

Keep the plain-HTTP limits of [Hold'em's ADR 0001](../../texas-holdem/docs/adr/0001-serve-phones-from-board.md): trusted home Wi-Fi, private build, no distribution.

## What must change

- **Simultaneous actions.** This is the main gap. Hold'em has one global revision and mostly one actor. Every change bumps it, including a join. In Hex Isle several players discard at once on a 7, and several may answer one trade offer. With a global revision, the first discard would make the others fail with 409. Give each discard request and trade offer its own ID, and check that ID instead. Hold'em's Show request already works this way: `Holdem.kt:199` checks the hand and request ID, not the revision.
- **Hidden state.** The phone needs a variable resource hand, action cards and hidden points. Board and other phones may get only counts. Resource hands are looked at constantly, so show them by default with a hide control, rather than hold to peek.
- **Game length.** 60 to 90 minutes in memory only is a risk: a crash or restart loses the game. Save state on Board after each accepted action, tokens included, and keep the table code. The address may still change after a restart, and then the cookie no longer matches the new host.
- **Command size.** Trades and discards fit in 256 bytes if they are compact counts, such as `offer:1,0,0,2,0:0,1,0,0,0`.
- **Late joins.** Lock seats when setup starts, as game night does with 423.

## Engine

The phone server is native Android code in a Godot plugin. The Web SDK docs in `scrap-salvo/node_modules/@board.fun/web-sdk` describe no way to listen for connections, and a web page cannot open a listening socket. So reusing this needs Godot, like Hold'em, not the Web SDK used by the other three games. A web build would need a separate relay computer or service.

## Recommendation

Build `hex-isle/` in Godot, with game rules in plain Kotlin tested on the JVM. Copy the connection files and adapt them; do not extract a shared package yet. An earlier decision was to keep phone pairing separate from poker rules, and to revisit a shared package with the next concrete game. Two games will show what is really common, and the simultaneous-action change will move that boundary.

First slice: two browsers scan, take seats, and each sees a different resource hand while Board shows only counts. Then two simultaneous discards, both accepted. That proves the risky part before any board drawing.

## Open

- Board placement: tap on Board only, or also from the phone? Suggested: build on Board, and keep hands, discards, trades and action cards on phones.
- Is saving a game across restarts needed in the first version?
- v13 phone actions had not been checked on real phones or Board as of 2026-12-27. Seats, rejoin and peek have passed there.
