import test from 'node:test'
import assert from 'node:assert/strict'
import { Game } from '../src/game.ts'

test('a deal has ten distinct pairs and can be finished in ten moves', () => {
  const game = new Game(1)
  assert.equal(game.cards.length, 20)
  assert.equal(new Set(game.cards).size, 10)
  for (const name of new Set(game.cards)) {
    game.flip(game.cards.indexOf(name))
    game.flip(game.cards.lastIndexOf(name))
  }
  assert.equal(game.complete, true)
  assert.equal(game.moves, 10)
  assert.deepEqual(game.scores, [10, 0])
})

test('a repeated tap cannot match itself; misses block extra taps until hidden', () => {
  const game = new Game(1)
  const miss = game.cards.findIndex(card => card !== game.cards[0])
  game.flip(0)
  game.flip(0)
  assert.equal(game.moves, 0)
  game.flip(miss)
  game.flip(game.cards.lastIndexOf(game.cards[0]))
  assert.deepEqual(game.open, [0, miss])
  assert.equal(game.matched.size, 0)
  game.hideMiss()
  assert.equal(game.turn, 0)
  assert.deepEqual(game.open, [])
  assert.equal(game.moves, 1)
})

test('a miss passes the turn; a match scores once and keeps the turn', () => {
  const game = new Game(2)
  game.flip(0)
  game.flip(game.cards.findIndex(card => card !== game.cards[0]))
  game.hideMiss()
  assert.equal(game.turn, 1)
  const partner = game.cards.lastIndexOf(game.cards[0])
  game.flip(0)
  game.flip(partner)
  game.flip(0)
  game.flip(partner)
  assert.equal(game.turn, 1)
  assert.deepEqual(game.scores, [0, 1])
  assert.equal(game.moves, 2)
  assert.deepEqual(game.open, [])
})
