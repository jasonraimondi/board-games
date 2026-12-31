# Pokémon Trading Card Game (1999 Base Set)

The Pokémon Trading Card Game of 1999 on Board, for two people, or for one against the computer. Board shows the table, and each phone holds one private hand.

There is no picture of it here, because the names, card texts and art belong to Nintendo, Creatures and GAME FREAK.

**How to play:** scan the code on Board with a phone, choose a deck there, and tap **Start**. [All steps](#play) are below.

It has every attack and Trainer in ten decks, setup with mulligans, conditions, six Prizes, Sudden Death and a rematch. The decks are the four theme decks of 1999, Overgrowth, Zap!, Brushfire and Blackout, and the constructed decks Haymaker, Rain Dance, Better Machamp, Dazed and Confused, Damage Swap and Buzzapdos. The folder also has reference notes on the original English game.

A match is saved after every answer. Close the app and open it again, and both phones carry on without scanning. An update that changes the rules ends a match in progress: phones, names and chosen decks stay, and **Start** begins a new one.

**Private home use only.** The card names and art are not ours: never publish or distribute the APK or the card images. Phones use unencrypted HTTP on Board's private address, port 8767, so play only on a network and with people you trust.

## Play

1. Put Board and one or two phones on the same non-isolated home Wi-Fi. No internet is needed. Each phone scans the code on Board and may set a name. The first phone gets the near side. For a match alone, one phone is enough: choose **Play the computer** on Board or **Computer** on the phone. Each person then chooses a deck on their own phone, also the same one twice. It is a secret: Board and the other phone show only that you have chosen, and the opponent learns the deck from the cards you play. The computer's deck is **Surprise me**, drawn at random and kept from you too, unless you choose one for it on the phone. When both sides are ready, **Start** is on Board and on the phone, and so is **Swap sides**.
2. **Setup.** If one player has no Basic Pokémon, the other sees that hand and may take up to two extra cards. Then both choose an Active and a Bench on their phones, face down until both are ready.
3. **Your turn.** Tap a card on the phone. Basic Pokémon go straight to the Bench. For Energy, Evolution cards and Trainers that need a target, tap a glowing Pokémon on Board or its button on the phone.
   With Blastoise in play, **Rain Dance** has no button of its own: play Water Energy on your Water Pokémon as often as you like before you attack. It does not use up the one Energy card of the turn. Both screens say when it is on, and why not while Blastoise is Asleep, Confused or Paralyzed.
   With Alakazam in play, **Damage Swap** has a button on Board and on the phone. Tap the Pokémon that gives, then the one that takes, then **Move 10** or all that fits. Repeat as often as you like, then tap **Done**.
   With Electrode in play, **Buzzap** has a button too. Tap the Pokémon that gets the Energy, then choose the type. Electrode is Knocked Out, the other player takes a Prize, and the card stays under that Pokémon as 2 Energy of that type.
4. **Attack**, **Retreat** and **End turn** are on Board and on the phone. Use either; the first tap counts. An attack ends the turn at once, with no second question.
5. **After a Knock Out,** one player takes a Prize and the other chooses a new Active, on Board or phone, in any order.
6. **Rematch** on either phone or Board keeps sides and decks, also a surprise, and shuffles again. **Change decks** goes back to the lobby with the same phones, names, sides and opponent. Each person chooses a deck again, the same or another, then **Start**. Nobody scans again. During a match, **Menu → Change decks** on Board does the same, but asks first because it ends that match.

A phone that reloads, locks or loses Wi-Fi keeps its seat; the match waits. For a lost phone, use **Menu → Players and phones → Connect new phone** on Board and scan again.

## Files

| File | Contents |
|---|---|
| [docs/contract.md](docs/contract.md) | How the rules, the phone server, the Board table and the phone page fit together |
| [RULES.md](RULES.md) | Components, card anatomy, setup, turn structure, combat, special conditions, and edge cases |
| [CARDS.md](CARDS.md) | Checklist, evolution lines, full stats and text for every card, and the preconstructed deck lists |
| [cards.json](cards.json) | The same cards as structured data, with links to card images |
| [decks.json](decks.json) | The two 30-card Starter Set decks, four theme decks, Haymaker, Rain Dance, Better Machamp, Dazed and Confused, Damage Swap and Buzzapdos as structured data, with the bonus Machamp under `extras` |

## Build on this Mac

Use Godot 4.6.3 and its matching Android export templates, Temurin 17, and the Android SDK paths in `build.sh`. The app was copied from [Texas Hold'em](../texas-holdem/) and installs beside it as `fun.boardtable.pokemon`.

```sh
bash build.sh jvm      # Kotlin tests, without browsers
bash build.sh table    # Board table test in Godot
bash build.sh test     # quick: both, plus one whole match with two phones in agent-browser
bash build.sh test-all # complete: both, plus every browser test
bash build.sh apk      # build/pokemon-debug.apk
```

**When to run which.** While you work, run `jvm --tests …` for the class you change, or `table`. Run `test` (about 3 minutes) before every commit. Run `test-all` (about 25 minutes) once, in the background, before a merge to `main` or an APK for Board, and after a change to `phone/hand.html`, `TableServer.kt` or `PlayTest`.

`jvm` and `test-all` pass further arguments to Gradle, such as `--tests 'pokemon.MatchTest'`. Tests pick a free port, so several worktrees can run them at once.

`PlayTest` joins the real rules, server, phone page and Board table: two browsers and simulated touches on `table.gd` play whole matches to a win, one with every battle action on Board, one with everything on the phones, one between Zap! and Blackout, and a planned match and rematch that mix both. At every step it checks that Board and both phones name the same player and the same next choice. `MATCH_CAPTURES=<folder> bash build.sh test-all --tests pokemon.PlayTest` opens a window and saves the table and both phones at the same moments.

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout, also when run in a worktree. The first Gradle run needs internet, or a copy of `build/home/gradle/` from another checkout.

**Card images** stay out of git. `bash fetch-cards.sh` downloads the 74 pictures, compares them with `card-images.sha256`, and writes JPEGs to `card-images/`. Copying that folder from another checkout works too. Tests pass without it. The APK build does not.

**Signing key.** Updates install only with the key that all Godot games share, so `build.sh apk` refuses any other and prints the command that copies the right one from the main checkout. Build every APK for Board in one checkout.

## Install

Only after approval, use the paired Board Connect CLI from this directory:

```sh
../scripts/board-install build/pokemon-debug.apk fun.boardtable.pokemon
```

## Downloads

Scans of the original Wizards of the Coast rulebooks, from a [preservation upload on the Internet Archive](https://archive.org/details/pokemon-gotta-catch-em-all-tcg-starter-rules-version-1-base-set-wotc-english):

- [Starter Rules, Version 1](https://archive.org/download/pokemon-gotta-catch-em-all-tcg-starter-rules-version-1-base-set-wotc-english/Pokemon%20Gotta%20Catch%20Em%20All%20TCG%20Starter%20Rules%20Version%201%20Base%20Set%20WOTC%20%28English%29.pdf) (PDF, 4 MB): the short rules from the Two-Player Starter Set
- [Advanced Rulebook, Version 1](https://archive.org/download/pokemon-gotta-catch-em-all-tcg-starter-rules-version-1-base-set-wotc-english/Pokemon%20TCG%20Advanced%20Rulebook%20Version%201%20WOTC%20%28English%29.pdf) (PDF): the full 60-card rules, and the main source for RULES.md
- [Rules, Version 2](https://archive.org/download/pokemon-gotta-catch-em-all-tcg-starter-rules-version-1-base-set-wotc-english/Pokemon%20Gotta%20Catch%20Em%20All%20Trading%20Card%20Game%20Rules%20Version%202%20Base%20Set%20Jungle%20Set%20WOTC%20%28English%29.pdf) (PDF, 34 MB): the full rules plus official Base Set and Jungle card lists

These are fan-uploaded scans, not an official release. The card data started from the open [pokemon-tcg-data](https://github.com/PokemonTCG/pokemon-tcg-data) project ([Base Set file](https://raw.githubusercontent.com/PokemonTCG/pokemon-tcg-data/master/cards/en/base1.json)).

## Accuracy

Names, HP, types, costs, damage, Weakness, Resistance, Retreat Cost, levels, and rules text were compared with images of the printed 1st Edition cards. Deck lists were compared with the rulebook and Bulbapedia. Later printings may differ slightly.

The source data was wrong in these places, and the files here follow the printed card:

| Card | Correction |
|---|---|
| 8 Machamp | Strikes Back: "is **already** Asleep, Confused, or Paralyzed" |
| 11 Nidoking | Level 48, not 23. Thrash: "30 damage **plus** Nidoking does 10 damage" |
| 49 Drowzee | Level 12, not 10 |
| 62 Sandshrew | Sand-attack: "**this** attack does nothing". The meaning is the attack the opponent tries, not Sand-attack |
| 78 Scoop Up | "1 of your **own** Pokémon" |
| 79 Super Energy Removal | "1 of your **own** Pokémon" |
| 90 Super Potion | "attached to **1 of** your own Pokémon" |

Flavor text and tournament legality were left out of `cards.json`. Its illustrator and Pokédex number fields come straight from the source data and were not checked.

## Rights

Pokémon names, card text, and artwork belong to Nintendo, Creatures, and GAME FREAK. This folder is for private home use. A game published from this repo would need its own names, text, and art, or a license.
