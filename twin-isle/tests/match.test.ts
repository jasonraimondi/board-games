import test from 'node:test'
import assert from 'node:assert/strict'
import { act, result, start, tileToPlace, turnOf } from '../src/match.ts'
import { tiles } from '../src/tiles.ts'
import type { Action, Island, Match, Placement, Player, Seat, Slot, Square, Terrain, Tile, Turn } from '../src/types.ts'

const terrains: Record<string, Terrain> = {
  D: 'dunes', P: 'palms', L: 'lagoon', M: 'meadow', G: 'mangrove', V: 'volcano',
}
const starCounts: Record<string, Square['stars']> = { 0: 0, 1: 1, 2: 2, 3: 3 }
const turnValues: Record<string, Turn> = { 0: 0, 1: 1, 2: 2, 3: 3 }

function square(text: string): Square {
  const terrain = terrains[text[0] ?? '']
  const stars = starCounts[text[1] ?? '']
  assert.ok(terrain && stars !== undefined, `bad square ${text}`)
  return { terrain, stars }
}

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

/** The land without the choice of paintings, which has its own test. */
const landOf = ({ size, squares }: Island) =>
  ({ size, squares: new Map([...squares].map(([key, { terrain, stars }]) => [key, { terrain, stars }])) })

function tile(number: number): Tile {
  const found = tiles[number - 1]
  assert.ok(found, `no tile ${number}`)
  return found
}

const deckOf = (...numbers: number[]) => numbers.map(tile)
const numbersIn = (column: readonly Slot[]) => column.map(slot => slot.tile.number)
const claimsIn = (column: readonly Slot[]) => column.map(slot => slot.claimedBy)
const claim = (slot: number): Action => ({ kind: 'claim', slot })
const put = (x: number, y: number, turn: Turn): Placement => ({ at: { x, y }, turn })
const play = (match: Match, ...actions: Action[]) => actions.reduce(act, match)

function assertTurn(match: Match, seat: Seat, number: number) {
  const turn = turnOf(match)
  assert.deepEqual({ seat: turn?.seat, tile: turn?.tile?.number }, { seat, tile: number })
}

function assertUnclaimed(match: Match, slots: number) {
  assert.deepEqual(claimsIn(match.next), Array(slots).fill(undefined))
}

test('the first column is dealt from the top of the deck and sorted by number', () => {
  const match = start(deckOf(30, 4, 21, 9, 48, 1, 17, 2), [2, 0, 3, 1], 5)
  assert.deepEqual(numbersIn(match.current), [4, 9, 21, 30])
  assert.deepEqual(match.next, [])
  assert.deepEqual(match.deck.map(({ number }) => number), [48, 1, 17, 2])
  assert.deepEqual(match.phase, { kind: 'opening', pawns: [2, 0, 3, 1] })
  assert.deepEqual(match.players.map(({ seat, island: { size, squares }, discards }) => [seat, size, squares.size, discards]), [
    [0, 5, 0, 0], [1, 5, 0, 0], [2, 5, 0, 0], [3, 5, 0, 0],
  ])
})

test('pawns claim in drawn order, then the lowest claimed number acts first', () => {
  const opening = start(deckOf(30, 4, 21, 9, 48, 1, 17, 2), [2, 0, 3, 1], 5)
  assert.deepEqual(turnOf(opening), { seat: 2 })
  const second = act(opening, claim(3))
  assert.deepEqual(turnOf(second), { seat: 0 })
  assert.deepEqual(second.next, [])

  const playing = play(second, claim(1), claim(2), claim(0))
  assert.deepEqual(claimsIn(playing.current), [1, 0, 3, 2])
  assert.deepEqual(numbersIn(playing.next), [1, 2, 17, 48])
  assert.deepEqual(playing.deck, [])
  assertTurn(playing, 1, 4)
})

test('two players each take two opening tiles in the order the four pawns are drawn', () => {
  const match = play(start(deckOf(1, 2, 3, 4, 5, 6, 7, 8), [1, 1, 0, 0], 7),
    claim(2), claim(0), claim(3), claim(1))
  assert.deepEqual(claimsIn(match.current), [1, 0, 1, 0])
  assert.deepEqual(match.players.map(({ seat, island: { size } }) => [seat, size]), [[0, 7], [1, 7]])
})

test('seats need not be next to each other', () => {
  const match = play(start(deckOf(1, 2, 3, 4), [3, 1, 3, 1], 5), claim(0), claim(1), claim(2), claim(3))
  assert.deepEqual(match.players.map(player => player.seat), [1, 3])
  const placed = act(match, { kind: 'turn', placement: put(1, 0, 0) })
  assert.deepEqual(placed.players.map(({ seat, island: { squares } }) => [seat, squares.size]), [[1, 0], [3, 2]])
})

test('with three players the unclaimed tile is skipped and leaves the game', () => {
  const opened = play(start(deckOf(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), [0, 1, 2], 5), claim(0), claim(2), claim(3))
  assertTurn(opened, 0, 1)
  const second = act(opened, { kind: 'turn', placement: put(1, 0, 0), claim: 3 })
  assertTurn(second, 1, 3)
  const third = act(second, { kind: 'turn', placement: put(1, 0, 0), claim: 1 })
  assertTurn(third, 2, 4)
  const advanced = act(third, { kind: 'turn', placement: put(1, 0, 0), claim: 2 })
  assert.deepEqual(numbersIn(advanced.current), [5, 6, 7, 8])
  assert.deepEqual(claimsIn(advanced.current), [undefined, 1, 2, 0])
  assert.deepEqual(numbersIn(advanced.next), [9, 10, 11, 12])
  assertUnclaimed(advanced, 4)
  assertTurn(advanced, 1, 6)
})

const twoRounds = () =>
  play(start(deckOf(1, 2, 3, 4, 5, 6, 7, 8), [0, 1, 2, 3], 5), claim(0), claim(1), claim(2), claim(3))

test('a turn places on the acting player and claims in the next column, leaving the earlier match unchanged', () => {
  const before = twoRounds()
  const after = act(before, { kind: 'turn', placement: put(0, 1, 1), claim: 2 })
  assert.deepEqual(after.players.map(({ island: { squares }, discards }) => [squares.size, discards]), [[2, 0], [0, 0], [0, 0], [0, 0]])
  assert.deepEqual(landOf(after.players[0]!.island), island('S\nD0\nD0'))
  assert.deepEqual(claimsIn(after.next), [undefined, undefined, 0, undefined])
  assert.equal(before.players[0]?.island.squares.size, 0)
  assertUnclaimed(before, 4)
})

test('illegal claims throw', () => {
  const opening = act(start(deckOf(1, 2, 3, 4, 5, 6, 7, 8), [0, 1, 2, 3], 5), claim(1))
  assert.throws(() => act(opening, claim(1)), /slot 1/i)
  assert.throws(() => act(opening, claim(4)), /slot 4/i)
  assert.throws(() => act(opening, claim(-1)), /slot -1/i)

  const playing = act(twoRounds(), { kind: 'turn', placement: put(1, 0, 0), claim: 2 })
  assert.throws(() => act(playing, { kind: 'turn', placement: put(1, 0, 0), claim: 2 }), /slot 2/i)
  assert.throws(() => act(playing, { kind: 'turn', placement: put(1, 0, 0), claim: 4 }), /slot 4/i)
  assert.throws(() => act(playing, { kind: 'turn', placement: put(1, 0, 0) }), /claim/i)
})

test('actions from another phase throw', () => {
  const opening = start(deckOf(1, 2, 3, 4), [0, 1, 2, 3], 5)
  assert.throws(() => act(opening, { kind: 'turn', placement: put(1, 0, 0) }), /opening/)
  const playing = play(opening, claim(0), claim(1), claim(2), claim(3))
  assert.throws(() => act(playing, claim(0)), /playing/)
  const placed: Action = { kind: 'turn', placement: put(1, 0, 0) }
  const over = play(playing, placed, placed, placed, placed)
  assert.deepEqual(over.phase, { kind: 'over' })
  assert.equal(turnOf(over), undefined)
  assert.throws(() => act(over, placed), /over/)
  assert.throws(() => act(over, claim(0)), /over/)
})

test('a claim in the last round throws', () => {
  const last = play(start(deckOf(1, 2, 3, 4), [0, 1, 2, 3], 5), claim(0), claim(1), claim(2), claim(3))
  assert.throws(() => act(last, { kind: 'turn', placement: put(1, 0, 0), claim: 1 }), /slot 1/i)
})

test('an illegal placement throws, and so does a discard while a placement exists', () => {
  assert.throws(() => act(twoRounds(), { kind: 'turn', placement: put(3, 0, 0), claim: 0 }), /cannot go/)
  assert.throws(() => act(twoRounds(), { kind: 'turn', claim: 0 }), /must be placed/)
})

const full = island(`
  P1 P0 P0 D0 D0
  P0 P1 L0 D0 D0
  L1 L0 S  D0 V2
  L0 M0 M2 G1 V3
  L0 M0 G0 G0 V0
`)

test('a tile with no legal placement is discarded and the pawn still claims', () => {
  const before = twoRounds()
  const stuck: Match = {
    ...before,
    players: before.players.map(player => player.seat === 0 ? { ...player, island: full } : player),
  }
  const after = act(stuck, { kind: 'turn', claim: 3 })
  assert.deepEqual(after.players.map(player => player.discards), [1, 0, 0, 0])
  assert.deepEqual(after.players[0]?.island, full)
  assert.deepEqual(claimsIn(after.next), [undefined, undefined, undefined, 0])
  assertTurn(after, 1, 2)
})

const totals = (match: Match, options?: Parameters<typeof result>[1]) => {
  const { scores, winners } = result(match, options)
  return { scores: scores.map(({ seat, score }) => ({ seat, score })), winners }
}

const finished = (...islands: Island[]): Match => ({
  phase: { kind: 'over' },
  players: islands.map((built, index): Player => {
    const seat = ([0, 1, 2, 3] as const)[index]
    assert.ok(seat !== undefined)
    return { seat, island: built, discards: 0 }
  }),
  current: [], next: [], deck: [],
})

test('bonuses count only when switched on', () => {
  const match = finished(full)
  const scoreWith = (options?: Parameters<typeof result>[1]) => result(match, options).scores[0]?.score
  assert.equal(scoreWith(), 38)
  assert.equal(scoreWith({ centered: true }), 48)
  assert.equal(scoreWith({ complete: true }), 43)
  assert.equal(scoreWith({ centered: true, complete: true }), 53)
})

test('the final scores show the land and each bonus apart', () => {
  const match = finished(full, island('S P1 P1'))
  const without = { seat: 1, score: 4, land: 4, centered: 0, complete: 0 }
  assert.deepEqual(result(match).scores, [{ seat: 0, score: 38, land: 38, centered: 0, complete: 0 }, without])
  assert.deepEqual(result(match, { centered: true }).scores, [{ seat: 0, score: 48, land: 38, centered: 10, complete: 0 }, without])
  assert.deepEqual(result(match, { complete: true }).scores, [{ seat: 0, score: 43, land: 38, centered: 0, complete: 5 }, without])
  assert.deepEqual(result(match, { centered: true, complete: true }).scores, [{ seat: 0, score: 53, land: 38, centered: 10, complete: 5 }, without])
})

test('the highest score wins even with a smaller region', () => {
  const { scores, winners } = totals(finished(island('S P0 P0 P0 P1'), island('S V3 V2')))
  assert.deepEqual(scores, [{ seat: 0, score: 4 }, { seat: 1, score: 10 }])
  assert.deepEqual(winners, [1])
})

test('a lower score loses even with the same largest region and stars', () => {
  assert.deepEqual(result(finished(island('S P1 P0'), island('S P0 P0 D1'))).winners, [0])
})

test('a tie goes to the largest region, before total stars', () => {
  const { scores, winners } = totals(finished(island('S P1 P1 P1 P0'), island('S P1 P1 P0\n-- P0 P0 P0')))
  assert.deepEqual(scores, [{ seat: 0, score: 12 }, { seat: 1, score: 12 }])
  assert.deepEqual(winners, [1])
})

test('the largest region counts even when it has no stars', () => {
  const { scores, winners } = totals(finished(island('S P1 P1'), island('S P1 P1 D0\n-- -- D0 D0')))
  assert.deepEqual(scores, [{ seat: 0, score: 4 }, { seat: 1, score: 4 }])
  assert.deepEqual(winners, [1])
})

test('a tie on the largest region goes to total stars across the island', () => {
  const { scores, winners } = totals(finished(island('S P1 P0 P0 P0'), island('S D0 D0 D0 D0\nP1 P1 -- -- --')))
  assert.deepEqual(scores, [{ seat: 0, score: 4 }, { seat: 1, score: 4 }])
  assert.deepEqual(winners, [1])
})

test('players still tied share the win', () => {
  const { winners } = result(finished(island('S P0 P0'), island('S P1 P0'), island('S M0 M1')))
  assert.deepEqual(winners, [1, 2])
})

type Game = {
  readonly deck: readonly number[]
  readonly pawns: readonly Seat[]
  readonly size: Island['size']
  readonly opening: readonly number[]
  readonly rounds: string
}

/** Each move reads seat#tile x,y,turn>claim, with "discard" in place of x,y,turn. */
function playGame({ deck, pawns, size, opening, rounds }: Game): Match {
  let match = play(start(deckOf(...deck), pawns, size), ...opening.map(claim))
  for (const move of rounds.trim().split(/\n|\|/)) {
    const parts = /^([0-3])#(\d+) (?:discard|(-?\d),(-?\d),([0-3]))(?:>([0-3]))?$/.exec(move.trim())
    assert.ok(parts, `bad move ${move}`)
    const [, seat, number, x, y, turn, slot] = parts
    const acting = turnOf(match)
    assert.equal(`${acting?.seat}#${acting?.tile?.number}`, `${seat}#${number}`)
    const facing = turnValues[turn ?? '']
    match = act(match, {
      kind: 'turn',
      ...(facing !== undefined && { placement: put(Number(x), Number(y), facing) }),
      ...(slot !== undefined && { claim: Number(slot) }),
    })
  }
  return match
}

function assertFinished(match: Match, discards: number[], islands: Island[]) {
  assert.deepEqual(match.phase, { kind: 'over' })
  assert.deepEqual(match.deck, [])
  assert.deepEqual(match.players.map(player => player.discards), discards)
  assert.deepEqual(match.players.map(player => landOf(player.island)), islands)
}

test('two players on 5×5 islands play 6 columns', () => {
  const match = playGame({
    deck: [4, 6, 47, 24, 11, 43, 20, 17, 39, 14, 3, 44, 28, 26, 33, 45, 29, 41, 9, 32, 2, 1, 12, 15],
    pawns: [0, 1, 0, 1],
    size: 5,
    opening: [3, 2, 1, 0],
    rounds: `
      1#4 0,-2,1>3 | 0#6 -1,1,3>2 | 1#24 -1,-2,1>1 | 0#47 0,1,0>0
      0#11 0,-1,3>3 | 1#17 1,-2,0>0 | 0#20 1,-1,1>2 | 1#43 0,1,2>1
      1#3 1,-1,1>0 | 1#14 1,1,1>1 | 0#39 -1,2,0>3 | 0#44 2,2,2>2
      1#26 2,0,3>1 | 1#28 2,1,1>2 | 0#33 2,0,3>3 | 0#45 2,1,0>0
      0#9 3,0,3>1 | 1#29 -2,-2,1>2 | 1#32 0,2,2>3 | 0#41 -1,-2,1>0
      0#1 2,-2,2 | 0#2 discard | 1#12 -2,0,1 | 1#15 discard
    `,
  })
  assertFinished(match, [1, 1], [
    island(`
      D0 M0 D0 D0 --
      M2 M0 D1 P0 L0
      P0 S  L0 L1 L0
      P0 G0 V2 V2 D0
      M0 G1 G2 M0 --
    `),
    island(`
      P1 P1 P0 P0 L0
      M0 D0 P0 P0 D0
      G0 -- S  P0 P1
      G0 G2 D0 D0 P1
      -- P0 L1 L0 L0
    `),
  ])
  assert.deepEqual(totals(match), {
    scores: [{ seat: 0, score: 30 }, { seat: 1, score: 45 }],
    winners: [1],
  })
  assert.deepEqual(totals(match, { centered: true, complete: true }), {
    scores: [{ seat: 0, score: 30 }, { seat: 1, score: 55 }],
    winners: [1],
  })
})

test('two players on 7×7 islands play 12 columns, and the centered bonus turns the result around', () => {
  const match = playGame({
    deck: [9, 37, 5, 17, 8, 32, 29, 31, 25, 14, 7, 43, 2, 40, 28, 1, 42, 48, 24, 26, 44, 19, 4, 11, 33, 30, 23, 21, 18, 22, 13, 38, 39, 12, 27, 41, 47, 34, 35, 20, 15, 3, 36, 6, 10, 46, 16, 45],
    pawns: [1, 0, 1, 0],
    size: 7,
    opening: [3, 0, 1, 2],
    rounds: `
      0#5 1,1,3>1 | 1#9 0,-1,2>2 | 0#17 0,-1,0>3 | 1#37 1,0,3>0
      1#8 0,2,3>3 | 0#29 0,1,2>2 | 1#31 1,1,0>0 | 0#32 2,-1,1>1
      1#7 -1,1,3>2 | 0#14 1,-3,1>3 | 0#25 1,2,0>1 | 1#43 2,2,1>0
      1#1 3,3,3>2 | 0#2 3,2,1>0 | 1#28 -2,-1,1>1 | 0#40 -1,-1,1>3
      0#24 1,3,0>2 | 1#26 -2,-2,2>3 | 1#42 0,-2,0>1 | 0#48 -3,-1,0>0
      0#4 -1,3,0>3 | 1#11 3,-1,2>2 | 0#19 3,1,3>1 | 1#44 0,3,0>0
      1#21 3,1,3>2 | 0#23 -3,-2,0>1 | 1#30 -2,1,2>3 | 0#33 2,-2,0>0
      0#13 -1,2,0>1 | 0#18 -2,3,2>3 | 1#22 3,4,2>0 | 1#38 0,4,0>2
      1#12 discard>1 | 0#27 -2,2,2>3 | 1#39 2,-2,0>2 | 0#41 -2,0,1>0
      0#20 -3,0,1>3 | 1#34 -3,0,3>2 | 1#35 -1,2,1>0 | 0#47 0,-2,2>1
      1#3 -1,4,2>2 | 0#6 2,-3,0>3 | 1#15 -3,2,1>0 | 0#36 -3,-3,0>1
      1#10 -2,2,1 | 0#16 0,-3,2 | 1#45 discard | 0#46 discard
    `,
  })
  assertFinished(match, [1, 2], [
    island(`
      D0 M1 G0 D0 D0 P0 P0
      D1 V0 V2 G0 L0 L1 P0
      D0 V3 V1 P0 L0 L1 --
      D1 D0 D0 S  P0 P0 P0
      L0 M2 M0 P1 P0 -- D1
      D0 P1 D0 P0 P1 D0 D0
      M0 P0 P0 P0 P1 D0 D0
    `, 7),
    island(`
      D0 P1 -- L0 M2 M0 G1
      P0 P1 L0 L0 M1 M0 M0
      L1 L0 L0 S  L0 -- M0
      D0 L1 L0 L0 L1 D0 D1
      D0 M0 L1 L0 -- D0 D0
      M0 M0 P0 M0 G2 G2 D0
      -- P0 P0 D0 G1 G0 D1
    `, 7),
  ])
  assert.deepEqual(totals(match), {
    scores: [{ seat: 0, score: 102 }, { seat: 1, score: 109 }],
    winners: [1],
  })
  assert.deepEqual(totals(match, { centered: true, complete: true }), {
    scores: [{ seat: 0, score: 112 }, { seat: 1, score: 109 }],
    winners: [0],
  })
})

test('three players play 12 columns and drop one tile from each', () => {
  const match = playGame({
    deck: [9, 37, 5, 17, 8, 32, 29, 31, 25, 14, 7, 43, 2, 40, 28, 1, 42, 48, 24, 26, 44, 19, 4, 11, 33, 30, 23, 21, 18, 22, 13, 38, 39, 12, 27, 41, 47, 34, 35, 20, 15, 3, 36, 6, 10, 46, 16, 45],
    pawns: [1, 0, 2],
    size: 5,
    opening: [3, 1, 0],
    rounds: `
      2#5 -1,0,2>1 | 0#9 -1,0,1>2 | 1#37 0,1,1>3
      2#29 -2,1,1>2 | 0#31 -1,-1,0>3 | 1#32 1,1,0>0
      1#7 -1,0,1>2 | 2#25 -2,-1,0>3 | 0#43 0,1,0>0
      0#1 0,2,2>3 | 1#28 2,0,2>2 | 2#40 1,1,2>1
      2#26 -2,-2,0>0 | 1#42 2,2,2>1 | 0#48 1,0,0>3
      2#4 -1,1,1>3 | 1#11 -1,2,2>2 | 0#44 2,2,3>1
      0#23 1,-1,0>3 | 1#30 -1,-1,3>1 | 2#33 1,2,2>2
      1#18 -2,0,1>1 | 2#22 0,-2,1>3 | 0#38 1,3,3>0
      0#12 3,1,3>3 | 1#27 2,-1,2>1 | 2#41 1,-2,1>0
      2#20 2,-2,1>3 | 1#34 0,-1,3>1 | 0#47 3,2,1>2
      1#6 1,-2,0>2 | 0#15 0,3,2>1 | 2#36 2,0,2>3
      0#16 discard | 1#45 -2,-1,3 | 2#46 2,2,3
    `,
  })
  assertFinished(match, [1, 0, 0], [
    island(`
      L1 D0 D1 V0 --
      L0 S  D0 V3 G0
      L0 D0 G2 G2 G0
      D0 D0 G1 M0 G0
      M0 D0 D0 -- V2
    `),
    island(`
      D0 D0 P0 P0 P0
      V2 L1 L1 D0 P1
      P0 L0 S  L0 P1
      M0 L0 L0 L1 P0
      M0 M0 M1 M2 L0
    `),
    island(`
      P1 D0 D1 D0 D1
      P1 D0 G0 M2 L0
      P0 P0 S  M1 D0
      P1 P0 D0 V1 V2
      M0 P0 P0 L1 G0
    `),
  ])
  assert.deepEqual(totals(match), {
    scores: [{ seat: 0, score: 44 }, { seat: 1, score: 50 }, { seat: 2, score: 47 }],
    winners: [1],
  })
  assert.deepEqual(totals(match, { centered: true, complete: true }), {
    scores: [{ seat: 0, score: 44 }, { seat: 1, score: 65 }, { seat: 2, score: 62 }],
    winners: [1],
  })
})

test('four players play 12 columns', () => {
  const match = playGame({
    deck: [4, 6, 47, 24, 11, 43, 20, 17, 39, 14, 3, 44, 28, 26, 33, 45, 29, 41, 9, 32, 2, 1, 12, 15, 37, 13, 40, 31, 46, 18, 42, 8, 21, 27, 38, 19, 22, 35, 30, 10, 23, 5, 16, 7, 36, 48, 34, 25],
    pawns: [0, 3, 1, 2],
    size: 5,
    opening: [3, 2, 1, 0],
    rounds: `
      2#4 0,2,3>3 | 1#6 1,1,3>2 | 3#24 -1,1,0>1 | 0#47 2,0,2>0
      0#11 -1,0,2>3 | 3#17 -2,1,3>0 | 1#20 0,-1,3>2 | 2#43 0,-2,1>1
      3#3 -1,2,2>0 | 2#14 1,-2,1>1 | 1#39 -1,1,3>3 | 0#44 1,1,0>2
      3#26 0,2,0>1 | 2#28 -1,1,2>2 | 0#33 0,2,3>3 | 1#45 2,-1,2>0
      1#9 -1,-2,2>1 | 3#29 -1,0,3>0 | 2#32 -2,0,0>2 | 0#41 -2,1,0>3
      3#1 1,-1,2>0 | 1#2 -1,-1,2>3 | 2#12 -1,-1,3>1 | 0#15 0,-1,2>2
      3#13 1,0,0>2 | 2#31 -2,2,0>0 | 0#37 -2,-2,0>3 | 1#40 2,-2,2>1
      2#8 -2,-2,1>2 | 1#18 0,1,1>1 | 3#42 0,-2,2>0 | 0#46 2,-1,2>3
      3#19 1,1,0>1 | 1#21 -2,0,1>3 | 2#27 1,1,1>2 | 0#38 1,-2,0>0
      0#10 -1,2,2>2 | 3#22 1,-2,0>1 | 2#30 -3,1,1>0 | 1#35 2,0,1>3
      2#5 discard>1 | 3#7 -2,-1,3>3 | 0#16 1,2,0>2 | 1#23 discard>0
      1#25 2,2,2 | 2#34 -3,-1,1 | 0#36 discard | 3#48 discard
    `,
  })
  assertFinished(match, [1, 1, 1, 1], [
    island(`
      L0 M1 -- D0 G1
      -- M0 D0 V2 G0
      M0 M0 S  V2 G0
      D0 M2 P0 M0 G2
      M0 M0 L1 D0 G0
    `),
    island(`
      L0 L0 L0 D0 V1
      D0 D0 D1 D0 V2
      D1 G1 S  P0 L1
      M0 M0 P0 P0 P0
      -- -- M0 D0 P1
    `),
    island(`
      -- L0 G0 D0 D0
      L1 L0 G0 G2 L0
      P0 L1 P0 S  --
      L1 L0 P1 P0 P1
      D0 L1 D0 P0 D0
    `),
    island(`
      L0 M2 L0 D1 G0
      L0 M0 D0 D0 --
      L0 P1 S  D0 P0
      P0 P1 D0 D1 P0
      P0 P0 P1 D0 --
    `),
  ])
  assert.deepEqual(totals(match), {
    scores: [{ seat: 0, score: 45 }, { seat: 1, score: 25 }, { seat: 2, score: 44 }, { seat: 3, score: 36 }],
    winners: [0],
  })
  assert.deepEqual(totals(match, { centered: true, complete: true }), {
    scores: [{ seat: 0, score: 55 }, { seat: 1, score: 35 }, { seat: 2, score: 44 }, { seat: 3, score: 46 }],
    winners: [0],
  })
})

test('a seat with two pawns holds its next unplayed tile, and none until the opening is over', () => {
  const numberFor = (match: Match, seat: Seat) => tileToPlace(match, seat)?.number
  let match = start(tiles, [2, 2, 1, 1], 5)
  match = act(match, { kind: 'claim', slot: 3 })
  assert.equal(numberFor(match, 2), undefined)
  for (const slot of [0, 1, 2]) match = act(match, { kind: 'claim', slot })
  assert.deepEqual([numberFor(match, 1), numberFor(match, 2)], [2, 1])
  match = act(match, { kind: 'turn', placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: 0 })
  assert.deepEqual([numberFor(match, 1), numberFor(match, 2), numberFor(match, 0)], [2, 4, undefined])
})
