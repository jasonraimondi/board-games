import test from 'node:test'
import assert from 'node:assert/strict'
import { dealGame, gameChoices } from '../src/deal.ts'
import type { Match } from '../src/types.ts'

function counter() {
  let step = 0
  return () => (step = (step + 37) % 101) / 101
}

const deal = (index: number, random = counter()) => {
  const choice = gameChoices[index]
  assert.ok(choice)
  return dealGame(choice, random)
}
const numbers = ({ current, deck }: Match) => [...current.map(({ tile }) => tile.number), ...deck.map(({ number }) => number)]
const pawns = ({ phase }: Match) => phase.kind === 'opening' ? [...phase.pawns].sort() : assert.fail('not in the opening')

test('the menu offers two, three and four players and the 7×7 game for two', () => {
  assert.deepEqual(gameChoices.map(({ seats, size }) => [seats.length, size]), [[2, 5], [3, 5], [4, 5], [2, 7]])
})

test('two players get 24 different tiles and two pawns each', () => {
  const match = deal(0)
  assert.equal(new Set(numbers(match)).size, 24)
  assert.equal(numbers(match).length, 24)
  assert.deepEqual(pawns(match), [1, 1, 2, 2])
})

test('every other game uses all 48 tiles, with two pawns each only in the 7×7 game', () => {
  for (const index of [1, 2, 3]) assert.equal(new Set(numbers(deal(index))).size, 48)
  assert.deepEqual([1, 2, 3].map(index => pawns(deal(index))), [[0, 2, 3], [0, 1, 2, 3], [1, 1, 2, 2]])
  assert.deepEqual(deal(3).players.map(({ island }) => island.size), [7, 7])
})

test('the random source decides the order of tiles and pawns', () => {
  let falling = 1
  const reversed = deal(2, () => falling -= 0.001)
  assert.deepEqual(reversed.current.map(({ tile }) => tile.number), [45, 46, 47, 48])
  assert.deepEqual(reversed.phase, { kind: 'opening', pawns: [3, 2, 1, 0] })
})
