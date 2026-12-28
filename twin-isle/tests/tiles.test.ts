import test from 'node:test'
import assert from 'node:assert/strict'
import { tiles } from '../src/tiles.ts'

test('there are 48 tiles numbered 1 to 48 in order', () => {
  assert.equal(tiles.length, 48)
  for (const [index, tile] of tiles.entries()) assert.equal(tile.number, index + 1)
})

test('each terrain has its printed number of squares and stars', () => {
  const totals: Record<string, { squares: number; stars: number }> = {}
  for (const { terrain, stars } of tiles.flatMap(tile => tile.squares)) {
    const total = (totals[terrain] ??= { squares: 0, stars: 0 })
    total.squares++
    total.stars += stars
  }
  assert.deepEqual(totals, {
    dunes: { squares: 26, stars: 5 },
    palms: { squares: 22, stars: 6 },
    lagoon: { squares: 18, stars: 6 },
    meadow: { squares: 14, stars: 6 },
    mangrove: { squares: 10, stars: 6 },
    volcano: { squares: 6, stars: 10 },
  })
})

test('stars sit on the right half of the tile', () => {
  assert.deepEqual(tiles[22]?.squares, [{ terrain: 'dunes', stars: 1 }, { terrain: 'volcano', stars: 0 }])
  assert.deepEqual(tiles[47]?.squares, [{ terrain: 'dunes', stars: 0 }, { terrain: 'volcano', stars: 3 }])
})
