# Pokémon Trading Card Game (1999 Base Set)

Reference notes on the original English Pokémon Trading Card Game: how it plays, what is in the box, and all 102 cards. There is no app here.

| File | Contents |
|---|---|
| [RULES.md](RULES.md) | Components, card anatomy, setup, turn structure, combat, special conditions, and edge cases |
| [CARDS.md](CARDS.md) | Checklist, evolution lines, full stats and text for every card, and the preconstructed deck lists |
| [cards.json](cards.json) | The same cards as structured data, with links to card images |
| [decks.json](decks.json) | The two 30-card Starter Set decks and four theme decks as structured data, with the bonus Machamp under `extras` |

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

Pokémon names, card text, and artwork belong to Nintendo, Creatures, and GAME FREAK. These notes are for reference. A game published from this repo would need its own names, text, and art, or a license.
