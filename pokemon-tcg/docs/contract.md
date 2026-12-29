# Contract between engine, Match, server, table and phone

Types are in `native/src/State.kt` and `native/src/Views.kt`. This page says what the types cannot. Real JSON for each moment is in `tests/samples/<moment>.json` as `{"board": …, "phones": [player 0, player 1]}`: `lobby` (one phone), `setup`, `turn`, `aiming`, `lure`, `knockout`, `lass`, `coin`, `result`. `tests/samples/cards.json` is the card data. `SamplesTest` fails if the samples and the views differ.

## Who owns which file

| Agent | Files | Tests |
|---|---|---|
| 2a engine core | `State.kt`, `Cards.kt`, `Game.kt`, new `Damage.kt` | `CardsTest.kt`, new `GameTest.kt` and other engine tests |
| 2b Board table | `table.gd`, `motion.gd`, `sound.gd` | `tests/table.gd`, `tests/board_fixture.gd` |
| 2c phone and server | `phone/hand.html`, `TableServer.kt`, `Match.kt`, `Views.kt`, `Seats.kt` | `MatchTest.kt`, `ServerTest.kt`, `BrowserTest.kt`, `SamplesTest.kt`, `Moments.kt`, `tests/samples/` |

Nobody in slice 2 edits `TablePlugin.kt`, `build.sh`, `prepare.sh`, `native/table.gradle`, `export_presets.cfg`, `project.godot` or this page. If one of them, or a file another agent owns, must change, report it to the coordinator. State and view types may only gain fields, each with a default. Never rename, remove or change the meaning of one.

`Game.kt` is a placeholder: it shuffles and deals seven cards to each side, opens no asks and refuses every answer. 2a replaces the class body and keeps its constructor. `Match` handles `join`, `status`, `name`, `start`, and `swap-sides`. 2c adds the rest below. `table.gd` draws only the lobby. `hand.html` shows the seat and a plain hand; its `send('answer' or 'aim', text)` already guards taps and resends.

## Signatures

```kotlin
interface Engine { val cards: List<CardDef>; val state: State; fun answer(ask: Int, player: Int, picks: List<String>): Boolean }
class Game(decks: List<List<CardDef>>, chance: Chance) : Engine
interface Chance { fun flip(): Boolean; fun shuffle(cards: List<Int>): List<Int> }
class Dice(seed: Long) : Chance
class CardBook(cardsJson: String, decksJson: String) { val cards: Map<String, CardDef>; fun deck(name: String): List<CardDef> }

fun boardView(players: List<PlayerView>, game: Engine?, aim: Aim?, notice: Notice? = null): BoardView
fun phoneView(player: Int, players: List<PlayerView>, game: Engine?, aim: Aim?): PhoneView

class Match(book: CardBook, clock: () -> Long, newGame: (List<List<CardDef>>, Long) -> Engine, saved: Save? = null) {
    val code: String; var notice: Notice?; fun save(): Save
    fun board(): String
    fun act(command: String): Boolean
    fun phone(action: String, token: String?, text: String = ""): Reply
}
class TableServer(host: String, page: String, book: CardBook, port: Int = 8767, image: (String) -> ByteArray?, saveFile: SaveFile?, newMatch: (Save?) -> Match) {
    val url: String; fun board(): String; fun act(command: String): Boolean; fun qr(): ByteArray; fun start(); fun stop()
}
```

`TableServer` holds the one lock around `Match`, so `Match` and `Engine` are not thread-safe. The engine never reads a clock.

Godot calls the plugin singleton `PokemonTable`. `tests/board_fixture.gd` stands in for it:

```gdscript
openTable(page: String, cards: String, decks: String) -> bool
tableQr() -> PackedByteArray            # 512x512, L8
tableBoard() -> String                  # BoardView as JSON
tableAct(command: String) -> bool       # false: refused, nothing changed
cardFaces() -> String                   # card number to CardDef, as JSON
cardImage(number: String) -> PackedByteArray   # JPEG 600x825, empty if missing
```

## Numbers and names

- **Player** is 0 or 1 everywhere. 0 sits at the near edge, 1 at the far edge. Index `players` and `sides` with it. An empty name is shown as "Player 1" or "Player 2".
- **Physical card**: 0 to 119, the index in `Engine.cards`. Player 0 owns 0 to 59, player 1 owns 60 to 119. It tells what the card is and its place in the deck list, so a view sends it only to the phone that may see that card (`HandCard.id`, `OptionView.from`). Board gets none: in a `Find` its keys are `find:<card number>` and `from` is null.
- **Card number**: the string in `cards.json`, such as `"30"`. Views use it for every visible card. Look up name, HP, attacks and text in the card data.
- **Pokémon ID** (`InPlay.id`) comes from the counter `State.nextPokemon`, never from the card, because Board shows it for face-down Pokémon. It stays the same through evolving and moving to the Bench.
- `EnergyCard` is one Energy card: its type and how many `units` it pays. Its text is the type, or `Colorless2` for Double Colorless Energy. An Electrode after its Buzzap is one card such as `Water2`. `PokemonView.energy` counts cards under these texts, `OptionView.energy` lists them, and keys use them. Costs count units. Everything else counts cards.
- **Turn** counts both players' turns from 1. It is 0 during setup. Nobody may evolve in turns 1 and 2. `shieldUntil` is the last turn in which the shield works. `energyTurn`, `enteredTurn`, `evolvedTurn` and `failedRetreatTurn` hold the turn in which that happened.
- `InPlay.stack` runs from the Basic to the top card. The last card in `discard` is on top. The first card in `deck` is drawn next.
- `prizes` is empty until setup ends. Then it has 6 slots, or 1 in Sudden Death. A taken slot becomes null and keeps its place.
- `defenders` holds attached Defenders. They go at the end of the opponent's turn, PlusPower at the end of its owner's.
- `effects` maps each `Lasting` effect to the last turn in which it works. Reaching the Bench or evolving clears it. `usedUp` (Leek Slap) stays as long as the Pokémon is in play. `doomed` is a Knock Out by Destiny Bond, whatever the damage.
- `State.step` goes up by one with each accepted answer. `nextAsk` and `nextEvent` never go back, also not for Sudden Death. A rematch is a new `Game`, so all of them, and Pokémon IDs, start again.
- `PokemonView.weakness` and `resistance` are null unless an attack changed them.
- A Pokémon Power is `CardDef.power`, and `powerWorks` tells whether it is on. A Power that only allows more has no option of its own: the ordinary option carries its name in `power`. Rain Dance does that for Water Energy, and such a `Play` leaves `energyTurn` alone. Damage Swap has its own `Swap` options in the `Menu`: `giver`, `pokemon` the taker, and `number` the damage, for 10 and for the most that fits. They have no limit per turn. Buzzap has `Buzz` options: `giver` the Electrode, `pokemon` the holder, and `loses` if the opponent then takes the last Prize. `PokemonView.under` lists the cards below the top one.
- JSON numbers arrive in Godot as floats. Every field is always present; "none" is `null`, or `[]` for lists.

## Asks

- An answer is accepted only if the ask is open and `ask.accepts(player, picks)` is true. Use that one check. A refused answer changes nothing.
- Each player has at most one open ask. While any other ask is open there is no `Menu`. An accepted `Menu` answer always closes it, and the next one has a new ID.
- With `result` set, `asks` is empty.
- Every legal action is an option, and an option is never illegal. Interfaces enable a control only if its key is offered. Never build or parse keys: send `key` as received and read the other `OptionView` fields.
- `Play.target` is null when the card needs no target. `effect = false` marks a play that does nothing, for "Play with no effect". `loses = true` marks Scoop Up on the last Pokémon. Only the phone of its owner knows, and it warns before it aims the card, so that Board shows the same as for any other card.

| Kind | Who, and when | Options | Min–max | Shown on |
|---|---|---|---|---|
| `Mulligan` | The opponent of a player without a Basic. `shown` holds the seven cards | `Seen` | 1 | Phone |
| `Bonus` | Same player, after the redraw | `PickNumber` 0 to 2 | 1 | Phone |
| `Active` | Both at once, once both have a Basic | `PickCard` | 1 | Phone |
| `Bench` | Each after their own `Active`. Pick order is Bench order. With no more Basics it has no options and is answered with an empty pick, so that nobody else can tell | `PickCard` | 0–5 | Phone |
| `Menu` | The turn player | `Play`, `Attack`, `Retreat`, `EndTurn` | 1 | Phone: everything. Board: `Attack`, `Retreat`, `EndTurn` |
| `Prize` | The player who takes a Prize | `PickPrize` | 1 | Both |
| `Replace` | The player whose Active is gone, after a Knock Out or Scoop Up | `PickPokemon` from the Bench | 1 | Both |
| `Lure` | The attacker | `PickPokemon` from the other Bench | 1 | Both |
| `Weakness`, `Resistance` | Porygon's attacks, before any coin flip. Conversion 1 asks only if the Defending Pokémon has a Weakness and no Barrier | `PickType`: `energy` the type, `pokemon` the one that changes | 1 | Both |
| `Buzzap` | Buzzap, after its `Menu` option: the type that Electrode gives | `PickType`: `energy` such as `Water2`, `pokemon` the holder | 1 | Both |
| `Energy` | Super Potion, Energy Removal or the cost of Super Energy Removal, if types differ | `PickEnergy` | 1 | Both |
| `Trade` | Energy Retrieval: the card to give up | `PickCard` from the hand | 1 | Phone |
| `Retrieve` | Energy Retrieval: Energy to take back. Not asked if the discard pile held none before the trade | `PickCard` from the discard pile | 0–2 | Phone |
| `Lass` | Both at once. `shown` holds the other hand | `Seen` | 1 | Phone |
| `Discard` | Computer Search or Item Finder: the cost | `PickCard` from the hand | 2 | Phone |
| `Search` | Computer Search, unless the deck is empty: any card in the deck, sorted so that the order of the deck stays secret | `PickCard` from the deck | 1 | Phone |
| `Return` | Maintenance: the cards for the deck | `PickCard` from the hand | 2 | Phone |
| `Offer` | Pokémon Trader: the Pokémon to give up | `PickCard` from the hand | 1 | Phone |
| `Fetch` | Pokémon Trader: the Pokémon to take, sorted like `Search`. `shown` holds the one given up. With none in the deck it offers only `Seen`, and nothing is traded | `PickCard` from the deck, or `Seen` | 1 | Phone |
| `Find` | Item Finder: a Trainer to take back, never the Item Finder just played. One option for each name | `PickCard` from the discard pile | 1 | Both |
| `Target` | Super Energy Removal, after its cost, if several opposing Pokémon have Energy | `PickPokemon` from the other side | 1 | Both |
| `Strip` | Super Energy Removal: which Energy to discard, also none | `PickEnergies` | 1 | Both |

The phone of the asked player gets every option. `Ask.onBoard()` leaves out what would show a hidden card, so an ask with no options on Board is answered on the phone: say who Board waits for. Board and phone have equal standing, and the first accepted answer counts. The later one is refused because its ask is closed.

**Setup.** Deal seven each. If neither has a Basic, both redraw with no ask. If one has none, the other gets `Mulligan`; on `Seen` the hand is redrawn, then `Bonus` is asked, then the check repeats. Then `Active` and `Bench`, Prizes, the first-player flip, and turn 1 with its draw.

**After Knock Outs.** One Knock Out opens `Prize` for one player and `Replace` for the other together. After a double Knock Out the player who is about to take a turn answers `Prize` and then `Replace` before the turn player is asked. A Pokémon on the Bench can also be Knocked Out. Each one is worth a Prize, and each Prize is its own ask. Wins are checked before any of these opens.

**Retreat** options are complete: one for each new Active and each distinct way to pay, with `pay` in enum order and Double Colorless Energy last. Payment stops as soon as the cost is covered, so `pay` may be worth one more than the cost but never holds a card too many. Board asks for Energy only if the offered `energy` lists differ, then for the Pokémon, and sends one key. A Trainer goes to the discard pile before its effect.

`DECKS` names every deck that `CardBook.deck` can load and the phones offer. Nobody has a deck at a new table.

**A deck is a secret of its player.** Board and the other phone get only `PlayerView.chosen`. `PhoneView.deck` goes to the phone that chose it. `PhoneView.computerDeck` goes to the person who plays the computer and holds only a deck they named; null means Surprise me, also after one was drawn. The names stay out of every other view, event and log. `SecretDecksTest` swaps the deck and compares everything that is sent.

`AttackInfo.built` and `CardDef.built` are true for every card in `DECKS`. An attack with text but no entry in `ATTACKS` would be false and is never offered.

## Aiming

`aim` is not part of the engine and is never saved. `Match` keeps at most one `Aim`. Its ID comes from a counter and changes with every accepted `aim` request, so a tap meant for an earlier card is refused. It is cleared by a new aim, a cancel, any accepted answer, or 4 seconds without contact from that phone. Board sees `aim.targets` but never which card is aimed (`from` is null). The other phone sees no aim. A card can be aimed only if an open `Menu` offers it with a target.

## Saving

`Save.kt` holds the save: engine version, table code, names, seat tokens with their last accepted answer, released tokens, the choices in the lobby (`choices`), and for a match its decks (`decks`), its seed and every accepted answer in order. A save without `choices` is from before decks were secret: its match goes on, and its lobby asks for decks again. `TableServer` writes `match.json` in the app's private folder after each change and before the reply. On start it replays the answers. `check` is a fingerprint of the last `State`, so a replay that ends elsewhere is refused. The save and any exception from reading it hold secrets: never log or send them.

`ENGINE_VERSION` must go up with every change to the rules, the card data or the fields of `State`. `VersionTest` plays 400 fixed matches and fails if they differ from the line for this version in `tests/engine-versions.txt`. Raise the constant, then add the line with `WRITE_SAMPLES=1 bash build.sh jvm --tests pokemon.VersionTest`.

`BoardView.notice` is null or:

| Notice | Meaning | Table |
|---|---|---|
| `OtherVersion` | The app was updated, so the saved match cannot go on | Lobby. Code, seats, names and chosen decks are kept; `start` begins a new match |
| `Damaged` | The saved match could not be opened | The same lobby, or an empty one with a new code if nothing could be read |
| `Unsaved` | The last change could not be written. The match goes on and saving is tried again at the next request | Any |

`start` and `close` clear it.

## Commands from Board

`act` returns false if it refuses.

| Command | When |
|---|---|
| `start`, `swap-sides` | Lobby. `start` needs both seats taken, by people who have chosen a deck or by the computer. A deck moves with its player |
| `computer <player>` | Lobby. The computer takes this open side if a person has the other. Without a player it leaves again |
| `think` | The computer answers its open ask, a moment later. False if nobody waits for it or it already thinks |
| `answer <ask> <key> <key>…` | Only keys from `onBoard()`. Board answers for whichever player owns the ask |
| `target <aim id> <pokemon>` | Plays the aimed card on that Pokémon |
| `release <player>` | Connect a new phone: the old cookie gets 410 and the next new scan takes that side. The name stays |
| `rematch` | After a result: same sides and decks, also a drawn one, new shuffle |
| `change-decks` | After a result: back to the lobby. Code, seats, names, the computer and the choice for it are kept. People choose a deck again, so that nobody can start before the other has chosen |
| `end-match` | Any match: the same lobby. Board sends it only after a confirmation; phones cannot |
| `close` | Always. New table code, empty lobby |

## Requests from phones

`GET /table/<code>/` is the page, `GET /cards.json` the card data and `GET /cards/<number>.jpg` a picture. Pictures may be cached; nothing else may. `POST /table/<code>/<action>` takes a plain text body of up to 256 bytes and returns a `PhoneView`. The seat comes from the cookie.

| Action | Body |
|---|---|
| `join`, `status`, `rematch`, `change-decks`, `start`, `swap-sides` | Empty |
| `computer` | The open side, or empty for a second person |
| `deck` | `<player> <name>` with a name from `DECKS`, for the own side or the computer's. For the computer, `<player>` alone is Surprise me: `start` draws a deck |
| `name` | The name |
| `answer` | `<ask> <key> <key>…`; only the ask ID for an empty pick |
| `aim` | `<ask> <card>` with the physical card; only the ask ID to cancel |

| Status | Meaning |
|---|---|
| 200 | Done. Also for the same `answer` text sent again by the seat that already got it accepted; it is not played twice |
| 403 | Unknown seat or action, or foreign origin |
| 404 | The table was closed |
| 409 | The ask is no longer open, or `join` found no free seat, or `rematch` or `change-decks` came without a result |
| 410 | Board connected a new phone to this side |
| 422 | The ask is open but the picks or the card are not allowed, or the name or the deck is refused |

Phones poll `status` every 400 ms and count as away after 4 seconds without contact.

## Computer

The computer is a side without a phone. Its `PlayerView.name` is `Computer`, which no person may take, and that is how Board and phone recognize it. In the lobby a second phone takes its place. Its asks reach Board without options, and only the computer answers them.

`Computer.decide(state)` first removes everything its player may not see. It then deals those cards at random in eight copies of the match and tries every answer in each copy with the real `Game`: the answer, then the best single Trainer that is still possible, then quick play to the end of the other side's turn, then a score for Prizes, HP, attacks and their Energy, conditions and cards in hand. The best average wins. It knows no card by name, so a new card needs no change here. It retreats once a turn at most, so a free Retreat cannot go on forever.

`table.gd` sets the pace: it sends `think` when its motion has ended and the last step has been visible for `COMPUTER_PAUSE`. `TableServer` finds the answer on its own thread, outside the lock, so Board and phones go on. The answers are saved like those of a person, so a replay never thinks again.

`GET /decks.json` gives the names and Energy types of `DECKS` for the lobby on the phones.

## Events

`events` holds the last 30 public facts, oldest first, with rising `n`. An event never names a hidden card. `player` is the owner of `pokemon` unless the table says otherwise. `text` is empty where not listed.

| Kind | Fields |
|---|---|
| `Mulligan` | `player` had no Basic |
| `First` | `player` goes first |
| `Turn` | `player`, `amount` turn number |
| `Draw` | `player`, `amount` cards |
| `Bench`, `Evolve` | `pokemon`, `card` the new card |
| `Attach` | `pokemon`, `card` the Energy, PlusPower or Defender, `text` is `Rain Dance` if that allowed it |
| `Trainer` | `player` who played `card`, `pokemon` the target or null |
| `Retreat` | `pokemon` that tries to retreat. No `Active` follows if the Confusion flip fails |
| `Active` | `pokemon`, `card`: the new Active after a retreat, Switch, Gust of Wind, Lure or Knock Out |
| `Attack` | `pokemon` attacks, `text` attack name |
| `Coins` | `player` who flips, `coins` true for heads, `text` attack name, `Confused`, `Asleep` or `Sand-attack` |
| `Damage` | `pokemon`, `amount`, `text` is `attack`, `self`, `poison` or `Strikes Back` |
| `Heal` | `pokemon`, `amount` damage removed |
| `Inflict`, `Cure` | `pokemon`, `text` is `Poisoned`, `Confused`, `Paralyzed` or `Asleep` |
| `Shield` | `pokemon` is protected (Stiffen, Withdraw) |
| `Lasting` | `pokemon`, `text` is `Barrier`, `Harden`, `Sand-attack` or `Destiny Bond`, as in `PokemonView.effects` |
| `Bond` | `pokemon` is Knocked Out by Destiny Bond |
| `Toss` | `player` discards `cards` from the hand |
| `Search` | `player` took a card from the deck. The card stays secret |
| `Discard` | `pokemon` it was attached to, `card`, `text` the Energy it gave if it was an Electrode, such as `Water2` |
| `Weakness`, `Resistance` | `pokemon`, `text` its new type |
| `Swap` | `pokemon` gave `amount` damage to `onto` by Damage Swap |
| `Return` | `player` shuffled `amount` cards from the hand into the deck. Nobody sees which |
| `Buzzap` | `pokemon` left play and is now the Energy `text` on `onto`, `card` is Electrode |
| `KnockOut` | `pokemon`, `card` its top card |
| `Prize` | `player` who takes it, `amount` slot |
| `Retrieve` | `player`, `card` one Energy or Trainer taken back |
| `Trade` | `player` traded `cards`: first the one that went into the deck, then the one that came to the hand. Both are shown |
| `ScoopUp` | `pokemon` left play, `card` its Basic, now in the hand of `player` |
| `SuddenDeath` | A new game with one Prize each |
| `Win` | `player` won. Reasons are in `result` |

## Building against the contract

- **2a** tests `Game` directly with a scripted `Chance`.
- **2b** uses the fixture: set `bridge.moment`, then read `bridge.sent` for the commands. `BOARD_CAPTURES=<folder>` saves one picture per moment, but only without `--headless`.
- **2c** passes `Match(BOOK, clock, { _, _ -> Rehearsal(states) })`. `Rehearsal` in `Moments.kt` is an `Engine` that checks answers like the real one and moves to the next state when all asks of the current one are answered. `PHONE_CAPTURES=<folder>` saves phone pictures.
- After adding a view field, run `WRITE_SAMPLES=1 bash build.sh jvm` and read the diff.
