import test from 'node:test'
import assert from 'node:assert/strict'
import { bonuses, bounds, createIsland, legalPlacements, place, regions, score } from '../src/island.ts'
import { tiles } from '../src/tiles.ts'
import type { Cell, Island, Placement, Square, Terrain, Tile, Turn } from '../src/types.ts'

const terrains: Record<string, Terrain> = {
  D: 'dunes', P: 'palms', L: 'lagoon', M: 'meadow', G: 'mangrove', V: 'volcano',
}
const starCounts: Record<string, Square['stars']> = { 0: 0, 1: 1, 2: 2, 3: 3 }

function square(text: string): Square {
  const terrain = terrains[text[0] ?? '']
  const stars = starCounts[text[1] ?? '']
  assert.ok(terrain && stars !== undefined, `bad square ${text}`)
  return { terrain, stars }
}

const tile = (first: string, second: string): Tile => ({ number: 1, squares: [square(first), square(second)] })

/** S is the start tile and -- is an empty square. */
function island(text: string, size: Island['size'] = 5): Island {
  const rows = text.trim().split('\n').map(row => row.trim().split(/\s+/))
  const startY = rows.findIndex(row => row.includes('S'))
  const startX = rows[startY]?.indexOf('S') ?? -1
  assert.ok(startX >= 0, 'no start tile')
  const squares = new Map<string, Square>()
  for (const [y, row] of rows.entries()) {
    for (const [x, cell] of row.entries()) {
      if (cell !== 'S' && cell !== '--') squares.set(`${x - startX},${y - startY}`, square(cell))
    }
  }
  return { size, squares }
}

const put = (x: number, y: number, turn: Turn): Placement => ({ at: { x, y }, turn })
const allows = (on: Island, piece: Tile, { at, turn }: Placement) =>
  legalPlacements(on, piece).some(legal => legal.at.x === at.x && legal.at.y === at.y && legal.turn === turn)

function newCells(before: Island, piece: Tile): Cell[] {
  return legalPlacements(before, piece).flatMap(placement =>
    [...place(before, piece, placement).squares.keys()]
      .filter(key => !before.squares.has(key))
      .map(key => {
        const [x, y] = key.split(',').map(Number)
        assert.ok(x !== undefined && y !== undefined)
        return { x, y }
      }))
}

const finished = island(`
  P1 P0 P0 D0 D0
  P0 P1 L0 D0 D0
  L1 L0 S  D0 V2
  L0 M0 M2 G1 V3
  L0 M0 G0 G0 V0
`)

test('every tile has 24 placements beside a lone start tile', () => {
  for (const piece of tiles) assert.equal(legalPlacements(createIsland(5), piece).length, 24, `tile ${piece.number}`)
})

test('turns point the second square clockwise from east', () => {
  const piece = tile('P1', 'D0')
  const secondSquares = ([[1, 0, 0], [0, 1, 1], [-1, 0, 2], [0, -1, 3]] as const).map(([x, y, turn]) => {
    const { squares } = place(createIsland(5), piece, put(x, y, turn))
    assert.equal(squares.get(`${x},${y}`)?.terrain, 'palms')
    return [...squares].find(([, { terrain }]) => terrain === 'dunes')?.[0]
  })
  assert.deepEqual(secondSquares, ['2,0', '0,2', '-2,0', '0,-2'])
})

test('placing a tile leaves the earlier island unchanged', () => {
  const before = createIsland(5)
  const after = place(before, tile('P1', 'D0'), put(1, 0, 0))
  assert.equal(before.squares.size, 0)
  assert.deepEqual([...after.squares], [
    ['1,0', { terrain: 'palms', stars: 1 }],
    ['2,0', { terrain: 'dunes', stars: 0 }],
  ])
})

test('an illegal placement throws', () => {
  assert.throws(() => place(createIsland(5), tile('P0', 'D0'), put(2, 0, 0)))
})

test('a five-wide row closes the columns on both sides, and a five-high column the rows', () => {
  const across = newCells(island('S P0 P0 P0 P0'), tile('P0', 'P0'))
  assert.equal(Math.min(...across.map(cell => cell.x)), 0)
  assert.equal(Math.max(...across.map(cell => cell.x)), 4)

  const down = newCells(island('S\nP0\nP0\nP0\nP0'), tile('P0', 'P0'))
  assert.equal(Math.min(...down.map(cell => cell.y)), 0)
  assert.equal(Math.max(...down.map(cell => cell.y)), 4)
})

test('a five-wide row can still grow on a 7×7 island', () => {
  const across = newCells(island('S P0 P0 P0 P0', 7), tile('P0', 'P0'))
  assert.equal(Math.min(...across.map(cell => cell.x)), -2)
  assert.equal(Math.max(...across.map(cell => cell.x)), 6)
})

test('a new tile never covers the start tile or a placed square', () => {
  const before = island('S P0 P0')
  const covered = newCells(before, tile('P0', 'P0')).filter(({ x, y }) => y === 0 && x >= 0 && x <= 2)
  assert.deepEqual(covered, [])
  assert.equal(allows(before, tile('P0', 'P0'), put(3, 0, 2)), false)
  assert.equal(allows(before, tile('P0', 'P0'), put(-1, 0, 0)), false)
})

test('terrain must match along an edge, not a corner', () => {
  const before = island('S L0 P0')
  assert.equal(allows(before, tile('P0', 'D0'), put(3, 1, 0)), false)
  assert.equal(allows(before, tile('P0', 'D0'), put(3, 0, 0)), true)
})

test('one matching edge is enough when another edge mismatches', () => {
  assert.equal(allows(island('S L0 P0'), tile('P0', 'D0'), put(2, 1, 2)), true)
})

test('a neighbor of another terrain is not a match', () => {
  assert.equal(allows(island('S L0 P0'), tile('D0', 'D0'), put(3, 0, 0)), false)
})

test('a full island has no legal placement', () => {
  assert.deepEqual(legalPlacements(finished, tile('P0', 'D0')), [])
})

test('bounds include the start tile', () => {
  assert.deepEqual(bounds(createIsland(5)), { minX: 0, maxX: 0, minY: 0, maxY: 0 })
  assert.deepEqual(bounds(island('-- P0\nS P0\nP0 --')), { minX: 0, maxX: 1, minY: -1, maxY: 1 })
})

test('regions are split by terrain, corners and the start tile', () => {
  const found = regions(finished).map(({ terrain, squares, stars }) => `${terrain} ${squares}x${stars}`)
  assert.deepEqual(found.sort(), [
    'dunes 5x0', 'lagoon 1x0', 'lagoon 4x1', 'mangrove 3x1', 'meadow 3x2', 'palms 5x2', 'volcano 3x5',
  ])
})

test('each region scores its squares times its stars', () => {
  assert.equal(score(createIsland(5)), 0)
  assert.equal(score(finished), 38)
  assert.equal(score(island(`
    P1 P1 P0 D0 P1
    P0 P0 P0 D0 P0
    -- -- S  D0 P0
    D0 D0 D0 D0 --
  `)), 15)
})

test('a full centered island earns both bonuses', () => {
  assert.deepEqual(bonuses(finished), { centered: 10, complete: 5 })
})

test('a full island with its start tile off center earns only the complete bonus', () => {
  assert.deepEqual(bonuses(island(`
    P0 P0 P0 P0 P0
    P0 S  P0 P0 P0
    P0 P0 P0 P0 P0
    P0 P0 P0 P0 P0
    P0 P0 P0 P0 P0
  `)), { centered: 0, complete: 5 })
})

test('the centered bonus allows gaps but needs the full reach on every side', () => {
  const cross = `
    -- -- P0 -- --
    -- -- P0 -- --
    P0 P0 S  P0 P0
    -- -- P0 -- --
    -- -- P0 -- --
  `
  assert.deepEqual(bonuses(island(cross)), { centered: 10, complete: 0 })
  assert.deepEqual(bonuses(island(cross, 7)), { centered: 0, complete: 0 })
  for (const tip of ['0,-2', '2,0', '0,2', '-2,0']) {
    const short = island(cross)
    const squares = new Map([...short.squares].filter(([key]) => key !== tip))
    assert.deepEqual(bonuses({ ...short, squares }), { centered: 0, complete: 0 }, `without ${tip}`)
  }
})

test('a 7×7 island needs three squares on every side and 48 placed squares', () => {
  const row = 'P0 P0 P0 P0 P0 P0 P0'
  const full = [row, row, row, 'P0 P0 P0 S P0 P0 P0', row, row, row].join('\n')
  assert.deepEqual(bonuses(island(full, 7)), { centered: 10, complete: 5 })
})

test('an island works out the places for a tile once, however often a drag asks', () => {
  const start = createIsland(5)
  const first = legalPlacements(start, tiles[0]!)
  assert.equal(legalPlacements(start, tiles[0]!), first)
  assert.notEqual(legalPlacements(start, tiles[1]!), first)
})
