export const animals = [
  'Clownfish', 'Octopus', 'Turtle', 'Starfish', 'Crab',
  'Whale', 'Jellyfish', 'Pufferfish', 'Seahorse', 'Penguin',
]

export function deal() {
  const deck = [...animals, ...animals]
  for (let i = deck.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[deck[i], deck[j]] = [deck[j], deck[i]]
  }
  return deck
}

export class Game {
  readonly cards = deal()
  readonly matched = new Set<number>()
  readonly scores = [0, 0]
  readonly players: 1 | 2
  open: number[] = []
  turn = 0
  moves = 0

  constructor(players: 1 | 2) {
    this.players = players
  }

  get complete() {
    return this.matched.size === this.cards.length
  }

  flip(index: number) {
    if (this.open.length === 2 || this.open.includes(index) || this.matched.has(index)) return false
    this.open.push(index)
    if (this.open.length === 1) return true

    this.moves++
    const [a, b] = this.open
    if (this.cards[a] === this.cards[b]) {
      this.matched.add(a).add(b)
      this.scores[this.turn]++
      this.open = []
    }
    return true
  }

  hideMiss() {
    if (this.open.length !== 2) return
    this.open = []
    if (this.players === 2) this.turn = 1 - this.turn
  }
}
