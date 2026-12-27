import test from 'node:test'
import assert from 'node:assert/strict'
import { Checkers } from '../src/checkers.ts'
import type { Kind, Piece, Side } from '../src/match.ts'

function perft(match: Checkers, depth: number): number {
  if (depth === 0) return 1
  return match.moves.reduce((total, move) => {
    const next = match.play(move)
    return total + perft(next, next.turn === match.turn ? depth : depth - 1)
  }, 0)
}

function setup(pieces: Record<number, [Side, Kind]>, turn: Side = 0, quiet = 0) {
  const cells: (Piece | undefined)[] = Array(64).fill(undefined)
  for (const [square, [side, kind]] of Object.entries(pieces)) {
    cells[Number(square)] = { id: Number(square), side, kind }
  }
  return new Checkers(cells, turn, quiet)
}

const targets = (match: Checkers) => match.moves.map(move => move.to).sort((a, b) => a - b)

test('legal moves match the published count for American checkers', () => {
  // Known perft counts for American checkers
  assert.equal(perft(Checkers.start(), 6), 36768)
  assert.equal(perft(Checkers.start(), 7), 179740)
})

test('a capture is mandatory', () => {
  const match = setup({ 42: [0, 'stone'], 35: [1, 'stone'], 47: [0, 'stone'], 1: [1, 'stone'] })
  assert.deepEqual(match.moves, [{ from: 42, to: 28, taken: 35 }])
})

test('the same stone must finish a chain before the turn passes', () => {
  const first = setup({ 49: [0, 'stone'], 42: [1, 'stone'], 28: [1, 'stone'], 7: [1, 'stone'] })
  const second = first.play(first.moves[0])
  assert.equal(second.turn, 0)
  assert.deepEqual(targets(second), [21])
  const done = second.play(second.moves[0])
  assert.equal(done.turn, 1)
  assert.equal(done.cells.filter(piece => piece?.side === 1).length, 1)
})

test('being crowned ends the turn even when another capture is open', () => {
  const match = setup({ 17: [0, 'stone'], 10: [1, 'stone'], 12: [1, 'stone'] })
  const next = match.play(match.moves[0])
  assert.equal(next.cells[3]?.kind, 'crowned')
  assert.equal(next.turn, 1)
})

test('only crowned stones move backward', () => {
  assert.deepEqual(targets(setup({ 28: [0, 'stone'] })), [19, 21])
  assert.deepEqual(targets(setup({ 28: [0, 'crowned'] })), [19, 21, 35, 37])
})

test('a side with no moves loses', () => {
  assert.deepEqual(setup({ 40: [0, 'stone'], 33: [1, 'stone'], 26: [1, 'stone'] }).result,
    { winner: 1, reason: 'No moves left' })
})

test('forty quiet moves each draws', () => {
  const match = setup({ 28: [0, 'crowned'], 1: [1, 'crowned'] }, 0, 79)
  assert.equal(match.result, undefined)
  assert.equal(match.play(match.moves[0]).result?.winner, undefined)
  assert.ok(match.play(match.moves[0]).result)
})
