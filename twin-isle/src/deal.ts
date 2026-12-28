import { start } from './match.ts'
import { tiles } from './tiles.ts'
import type { Island, Match, Seat } from './types.ts'

export type GameChoice = { readonly label: string; readonly seats: readonly Seat[]; readonly size: Island['size'] }

export const twoPlayers: GameChoice = { label: '2 players', seats: [1, 2], size: 5 }

export const gameChoices: readonly GameChoice[] = [
  twoPlayers,
  { label: '3 players', seats: [0, 2, 3], size: 5 },
  { label: '4 players', seats: [0, 1, 2, 3], size: 5 },
  { label: '2 players, 7×7', seats: [1, 2], size: 7 },
]

function shuffle<T>(items: readonly T[], random: () => number): readonly T[] {
  return items
    .map(item => ({ item, order: random() }))
    .sort((a, b) => a.order - b.order)
    .map(({ item }) => item)
}

export function dealGame({ seats, size }: GameChoice, random: () => number): Match {
  const isDuel = seats.length === 2
  const deck = shuffle(tiles, random)
  return start(
    isDuel && size === 5 ? deck.slice(0, 24) : deck,
    shuffle(isDuel ? [...seats, ...seats] : seats, random),
    size,
  )
}
