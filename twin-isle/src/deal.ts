import { start } from './match.ts'
import type { Setup } from './setup.ts'
import { tiles } from './tiles.ts'
import type { Match } from './types.ts'

function shuffle<T>(items: readonly T[], random: () => number): readonly T[] {
  return items
    .map(item => ({ item, order: random() }))
    .sort((a, b) => a.order - b.order)
    .map(({ item }) => item)
}

export function dealGame({ seats, size }: Pick<Setup, 'seats' | 'size'>, random: () => number): Match {
  const isDuel = seats.length === 2
  const deck = shuffle(tiles, random)
  return start(
    isDuel && size === 5 ? deck.slice(0, 24) : deck,
    shuffle(isDuel ? [...seats, ...seats] : seats, random),
    size,
  )
}
