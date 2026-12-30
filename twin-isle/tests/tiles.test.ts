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
  const starsOn = (index: number) => tiles[index]?.squares.map(({ terrain, stars }) => ({ terrain, stars }))
  assert.deepEqual(starsOn(22), [{ terrain: 'dunes', stars: 1 }, { terrain: 'volcano', stars: 0 }])
  assert.deepEqual(starsOn(47), [{ terrain: 'dunes', stars: 0 }, { terrain: 'volcano', stars: 3 }])
})

test('each tile always has the same paintings', () => {
  const picturesOf = (number: number) => tiles[number - 1]?.squares.map(({ picture }) => picture)
  assert.deepEqual([1, 2, 3, 12, 23, 40, 45, 46, 47, 48].map(picturesOf),
    [[0, 1], [2, 3], [0, 1], [0, 1], [5, 0], [1, 0], [2, 3], [0, 3], [1, 0], [4, 1]])
})
