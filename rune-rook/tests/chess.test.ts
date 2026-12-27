import test from 'node:test'
import assert from 'node:assert/strict'
import { Chess } from '../src/chess.ts'
import type { Kind } from '../src/match.ts'

function perft(match: Chess, depth: number): number {
  if (depth === 0) return 1
  return match.moves.reduce((total, move) => total + perft(match.play(move), depth - 1), 0)
}

const at = (name: string) => (8 - Number(name[1])) * 8 + 'abcdefgh'.indexOf(name[0])

function play(match: Chess, moves: string, promote?: Kind) {
  for (const text of moves.split(' ')) {
    const move = match.moves.find(({ from, to, promote: kind }) =>
      from === at(text.slice(0, 2)) && to === at(text.slice(2)) && kind === promote)
    assert.ok(move, `${text} should be legal`)
    match = match.play(move)
  }
  return match
}

// Published perft counts: https://www.chessprogramming.org/Perft_Results
const positions = [
  ['the opening', undefined, 3, 8902],
  ['castling and pins', 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', 3, 97862],
  ['en passant and rook endings', '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', 4, 43238],
  ['promotions', 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', 3, 9467],
] as const

for (const [name, fen, depth, count] of positions) {
  test(`legal moves match the published count for ${name}`, () => {
    assert.equal(perft(Chess.fromFen(fen), depth), count)
  })
}

test("fool's mate wins for obsidian", () => {
  assert.deepEqual(play(Chess.fromFen(), 'f2f3 e7e5 g2g4 d8h4').result, { winner: 1, reason: 'Checkmate' })
})

test('a trapped king that is not in check draws', () => {
  const match = play(Chess.fromFen('7k/8/6K1/8/8/8/8/5Q2 w - - 0 1'), 'f1f7')
  assert.deepEqual(match.result, { reason: 'Stalemate' })
})

test('castling moves the rook beside the king', () => {
  const { cells } = play(Chess.fromFen('4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1'), 'e1c1')
  assert.equal(cells[at('c1')]?.kind, 'king')
  assert.equal(cells[at('d1')]?.kind, 'rook')
  assert.equal(cells[at('a1')], undefined)
})

test('a pawn can promote to a knight', () => {
  const match = play(Chess.fromFen('8/P6k/8/8/8/8/8/K7 w - - 0 1'), 'a7a8', 'knight')
  assert.equal(match.cells[at('a8')]?.kind, 'knight')
})

test('the third repetition of a position draws, not the second', () => {
  const shuffle = 'g1f3 g8f6 f3g1 f6g8'
  const second = play(Chess.fromFen(), shuffle)
  assert.equal(second.result, undefined)
  assert.equal(play(second, shuffle).result?.reason, 'The same position came up three times')
})

test('the fiftieth quiet move draws', () => {
  const match = Chess.fromFen('4k3/8/8/8/8/8/8/R3K3 w - - 99 80')
  assert.equal(match.result, undefined)
  assert.equal(play(match, 'a1a2').result?.winner, undefined)
  assert.match(play(match, 'a1a2').result!.reason, /Fifty/)
})

test('only positions that cannot reach mate draw for lack of material', () => {
  const draws = (board: string) => Chess.fromFen(`${board} w - - 0 1`).result !== undefined
  assert.equal(draws('4k3/8/8/8/8/8/8/4K3'), true)
  assert.equal(draws('4k3/8/8/8/8/8/8/4KN2'), true)
  assert.equal(draws('2b1k3/8/8/8/8/8/8/4KB2'), true)
  assert.equal(draws('4kb2/8/8/8/8/8/8/4KB2'), false)
  assert.equal(draws('4k3/8/8/8/8/8/P7/4K3'), false)
  assert.equal(draws('4k3/8/8/8/8/8/8/4KNN1'), false)
})
