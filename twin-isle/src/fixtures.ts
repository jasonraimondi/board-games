import { bounds, createIsland, legalPlacements, place, score } from './island.ts'
import { createPlan, type Plan } from './plan.ts'
import { tiles } from './tiles.ts'
import type { Island, Match, Placement, Player, Seat, Slot, Tile } from './types.ts'

type Scene = { readonly match: Match; readonly plan: Plan }

function tile(number: number): Tile {
  const found = tiles[number - 1]
  if (!found) throw new Error(`No tile ${number}`)
  return found
}

const span = (island: Island) => {
  const { minX, maxX, minY, maxY } = bounds(island)
  return maxX - minX + maxY - minY
}

function grow(size: Island['size'], numbers: readonly number[]): Island {
  return numbers.map(tile).reduce((island, piece) => {
    const [best] = legalPlacements(island, piece)
      .map(placement => place(island, piece, placement))
      .sort((a, b) => score(b) - score(a) || span(a) - span(b))
    if (!best) throw new Error(`No room for tile ${piece.number}`)
    return best
  }, createIsland(size))
}

const player = (seat: Seat, numbers: readonly number[], size: Island['size'] = 5): Player =>
  ({ seat, island: grow(size, numbers), discards: 0 })

const slot = (number: number, claimedBy?: Seat): Slot => ({ tile: tile(number), claimedBy })

const deckOf = (count: number) => tiles.slice(0, count)

const four: Match = {
  phase: { kind: 'playing', slot: 1 },
  players: [
    player(0, [19, 3, 28, 41, 10, 17]),
    player(1, [24, 13, 37, 46, 16]),
    player(2, [23, 40, 1, 30, 14]),
    player(3, [31, 7, 42, 36, 21]),
  ],
  current: [slot(4, 0), slot(18, 2), slot(39, 3), slot(48, 1)],
  next: [slot(6), slot(25, 0), slot(33), slot(47)],
  deck: deckOf(20),
}

const waiting: Scene = { match: four, plan: createPlan() }

const planWith = (placements: readonly (readonly [Seat, Placement])[], claim?: Plan['claim']): Plan => ({
  ...createPlan(),
  previews: new Map(placements.map(([seat, placement]) => [seat, { placement, held: 0 }])),
  claim,
})

const firstLegal = (match: Match, seat: Seat, number: number): Placement => {
  const placement = match.players
    .filter(player => player.seat === seat)
    .flatMap(({ island }) => legalPlacements(island, tile(number)))
    .at(-1)
  if (!placement) throw new Error(`Tile ${number} has no legal placement`)
  return placement
}

const two: Match = {
  phase: { kind: 'playing', slot: 2 },
  players: [player(1, [19, 34, 3, 26, 37, 12, 5]), player(2, [23, 45, 13, 1, 41, 15, 38])],
  current: [slot(8, 1), slot(16, 2), slot(29, 2), slot(43, 1)],
  next: [slot(9, 1), slot(22, 2), slot(32), slot(48)],
  deck: deckOf(4),
}

const three: Match = {
  ...four,
  phase: { kind: 'playing', slot: 0 },
  players: [player(0, [19, 3, 28, 41, 10]), player(2, [23, 40, 1, 30, 14]), player(3, [31, 7, 42, 36, 21])],
  current: [slot(4, 0), slot(18), slot(39, 3), slot(48, 2)],
  next: [slot(6), slot(25), slot(33), slot(47)],
}

const seven: Match = {
  ...two,
  players: [
    player(0, [19, 34, 3, 26, 37, 12, 5, 20, 44, 11, 17, 24, 36], 7),
    player(3, [23, 45, 13, 1, 41, 15, 38, 40, 30, 48, 2, 21, 14], 7),
  ],
  current: [slot(8, 0), slot(16, 3), slot(29, 3), slot(43, 0)],
  next: [slot(9, 0), slot(22, 3), slot(32), slot(47)],
  deck: deckOf(16),
}

const last: Match = {
  phase: { kind: 'playing', slot: 0 },
  players: [
    player(0, [7, 2, 19, 5, 38, 6, 47, 21, 26, 17, 16]),
    player(1, [23, 34, 27, 29, 1, 14, 13, 48, 36, 9, 11]),
    player(2, [31, 18, 45, 39, 20, 4, 3, 24, 33, 22, 12]),
    player(3, [28, 32, 37, 43, 40, 44, 30, 35, 42, 8, 41]),
  ],
  current: [slot(10, 0), slot(15, 1), slot(25, 2), slot(46, 3)],
  next: [],
  deck: [],
}

const shared: Match = {
  phase: { kind: 'over' },
  players: [player(0, [19, 3, 28]), player(1, [19, 3, 28]), player(2, [19, 3, 28]), player(3, [19, 3, 28])],
  current: [], next: [], deck: [],
}

const opening: Match = {
  phase: { kind: 'opening', pawns: [3, 0] },
  players: [player(0, []), player(1, []), player(2, []), player(3, [])],
  current: [slot(4, 1), slot(18), slot(39, 2), slot(48)],
  next: [],
  deck: deckOf(44),
}

export const fixtures: Readonly<Record<string, Scene>> = {
  two: { ...waiting, match: two },
  three: { ...waiting, match: three },
  four: waiting,
  seven: { match: seven, plan: planWith([[0, firstLegal(seven, 0, 43)]]) },
  last: { ...waiting, match: last },
  shared: { ...waiting, match: shared },
  opening: { match: opening, plan: planWith([], { seat: 3, slot: 1 }) },
  legal: {
    match: four,
    plan: {
      ...planWith([[2, firstLegal(four, 2, 18)]], { seat: 2, slot: 3 }),
      touches: new Map([[-1, { kind: 'drag', seat: 1, held: 0, turn: 1, offsetY: 60, x: 1560, y: 420 }]]),
    },
  },
  illegal: {
    match: four,
    plan: planWith([[1, { at: { x: 0, y: -1 }, turn: 3 }], [2, { at: { x: 1, y: -4 }, turn: 1 }]]),
  },
}
