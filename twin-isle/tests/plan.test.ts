import test from 'node:test'
import assert from 'node:assert/strict'
import { cancelTouches, commit, createPlan, dragOf, moveOf, readyMove, settlingMove, touch, type Commit, type Table, type Target } from '../src/plan.ts'
import type { Contact } from '../src/contacts.ts'
import type { Cell, Island, Seat, Square, Tile } from '../src/types.ts'

const tile: Tile = { number: 13, squares: [{ terrain: 'palms', stars: 0 }, { terrain: 'dunes', stars: 0 }] }
const empty: Island = { size: 5, squares: new Map() }
const lagoon: Square = { terrain: 'lagoon', stars: 0 }
/** Water on all four sides of the start tile, so a palms and dunes tile fits nowhere. */
const noRoom: Island = { size: 5, squares: new Map([['1,0', lagoon], ['-1,0', lagoon], ['0,1', lagoon], ['0,-1', lagoon]]) }

/** Pixel at the middle of each seat's start tile, and which way its x and y grow. */
const starts = [
  { x: 492, y: 804, sign: 1 },
  { x: 492, y: 276, sign: -1 },
  { x: 1428, y: 276, sign: -1 },
  { x: 1428, y: 804, sign: 1 },
] as const

function cellAt(seat: Seat, x: number, y: number): Cell | undefined {
  const start = starts[seat]
  const cell = {
    x: Math.round((x - start.x) / 72) * start.sign || 0,
    y: Math.round((y - start.y) / 72) * start.sign || 0,
  }
  return Math.abs(cell.x) <= 3 && Math.abs(cell.y) <= 3 ? cell : undefined
}

const trays = ['84,700', '84,380', '1836,380', '1836,700'] as const

function game(options: Partial<Pick<Table, 'openSlots'>> & { island?: Island } = {}) {
  const targets: Record<string, Target> = {
    '84,700': { kind: 'tile', seat: 0, square: 0 },
    '156,700': { kind: 'tile', seat: 0, square: 1 },
    '84,380': { kind: 'tile', seat: 1, square: 0 },
    '1836,380': { kind: 'tile', seat: 2, square: 0 },
    '1836,700': { kind: 'tile', seat: 3, square: 0 },
    '120,820': { kind: 'rotate', seat: 0 },
    '120,200': { kind: 'rotate', seat: 1 },
    '120,900': { kind: 'done', seat: 0 },
    '120,140': { kind: 'done', seat: 1 },
    '1064,252': { kind: 'slot', slot: 0 },
    '1064,444': { kind: 'slot', slot: 1 },
    '1064,636': { kind: 'slot', slot: 2 },
  }
  let plan = createPlan()
  const table = {
    targetAt: (x: number, y: number) => targets[`${x},${y}`],
    cellAt,
    active: { seat: 0 as Seat, tile, island: options.island ?? empty },
    openSlots: options.openSlots ?? [0, 2],
    canFingerPick: true,
    now: 10_000,
  }
  const commits: Commit[] = []
  const at = (point: string) => {
    const [x, y] = point.split(',').map(Number)
    assert.ok(x !== undefined && y !== undefined)
    return { x, y }
  }
  const send = (id: number, phase: Contact['phase'], point: string) => {
    const result = touch(plan, { id, phase, ...at(point) }, table)
    plan = result.plan
    if (result.commit) commits.push(result.commit)
  }
  return {
    table, targets, commits, send,
    tap(point: string, id = 50) {
      send(id, 'down', point)
      send(id, 'up', point)
    },
    drag(from: string, to: string, id = 1) {
      send(id, 'down', from)
      send(id, 'move', to)
      send(id, 'up', to)
    },
    pause() { plan = cancelTouches(plan) },
    move: (seat: Seat) => moveOf(plan, seat),
    placement: (seat: Seat) => moveOf(plan, seat).placement,
    held: (seat: Seat) => dragOf(plan, seat),
    ready: () => readyMove(plan, table),
    settling: () => settlingMove(plan, table),
    early: () => plan.earlyPicks,
    finish() {
      const result = commit(plan, table)
      plan = result.plan
      if (result.commit) commits.push(result.commit)
    },
  }
}

test('the dragged square sits 60 px from the finger toward the table center, on both sides', () => {
  const { send, held } = game()
  send(1, 'down', '84,700')
  send(1, 'move', '300,900')
  send(2, 'down', '84,380')
  send(2, 'move', '300,200')
  assert.deepEqual([held(0)?.x, held(0)?.y], [300, 840])
  assert.deepEqual([held(1)?.x, held(1)?.y], [300, 260])
})

test('a finger that crosses the middle of the table keeps its tile on the same side', () => {
  const { send, held } = game()
  send(1, 'down', '84,700')
  send(1, 'move', '300,500')
  assert.equal(held(0)?.y, 440)
})

test('four drags at once each follow their own contact', () => {
  const { send, placement } = game()
  trays.forEach((tray, seat) => send(seat + 1, 'down', tray))
  send(4, 'move', '1428,936')
  send(2, 'move', '420,216')
  send(1, 'move', '564,864')
  send(3, 'move', '1428,144')
  const during = ([0, 1, 2, 3] as const).map(placement)
  send(3, 'up', '1428,144')
  send(1, 'up', '564,864')
  send(4, 'up', '1428,936')
  send(2, 'up', '420,216')
  const expected = [
    { at: { x: 1, y: 0 }, turn: 0 },
    { at: { x: 1, y: 0 }, turn: 0 },
    { at: { x: 0, y: 1 }, turn: 0 },
    { at: { x: 0, y: 1 }, turn: 0 },
  ]
  assert.deepEqual(during, expected)
  assert.deepEqual(([0, 1, 2, 3] as const).map(placement), expected)
})

test('a drag stays with the seat it started on when it crosses another island', () => {
  const { drag, placement } = game()
  drag('84,700', '1428,864')
  assert.equal(placement(3), undefined)
  assert.equal(placement(0), undefined)
})

test('holding the second square puts that square under the drag', () => {
  const { drag, placement } = game()
  drag('156,700', '420,864')
  assert.deepEqual(placement(0), { at: { x: -2, y: 0 }, turn: 0 })
})

test('letting go leaves a preview even where the tile is not legal', () => {
  const { drag, placement, held, ready, tap } = game()
  drag('84,700', '708,1080')
  tap('1064,252')
  assert.deepEqual(placement(0), { at: { x: 3, y: 3 }, turn: 0 })
  assert.equal(held(0), undefined)
  assert.equal(ready(), undefined)
})

test('letting go off the island returns the tile to the tray', () => {
  const { drag, targets, placement } = game()
  drag('84,700', '564,864')
  targets['564,804'] = { kind: 'tile', seat: 0, square: 0 }
  drag('564,804', '84,760')
  assert.equal(placement(0), undefined)
})

test('a second finger on a held tile does nothing', () => {
  const { send, placement } = game()
  send(1, 'down', '84,700')
  send(2, 'down', '156,700')
  send(2, 'move', '420,864')
  assert.equal(placement(0), undefined)
  send(1, 'move', '564,864')
  send(2, 'up', '420,864')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 0 })
  send(1, 'move', '564,936')
  assert.deepEqual(placement(0), { at: { x: 1, y: 1 }, turn: 0 })
})

test('Rotate turns the preview clockwise around the first square when that was held', () => {
  const { drag, tap, placement } = game()
  drag('84,700', '564,864')
  const seen = [1, 2, 3, 4].map(() => { tap('120,820'); return placement(0) })
  assert.deepEqual(seen, [
    { at: { x: 1, y: 0 }, turn: 1 },
    { at: { x: 1, y: 0 }, turn: 2 },
    { at: { x: 1, y: 0 }, turn: 3 },
    { at: { x: 1, y: 0 }, turn: 0 },
  ])
})

test('tapping the preview turns it around the second square when that was held', () => {
  const { drag, tap, targets, placement } = game()
  drag('156,700', '420,864')
  targets['348,804'] = { kind: 'tile', seat: 0, square: 0 }
  const seen = [1, 2, 3, 4].map(() => { tap('348,804'); return placement(0) })
  assert.deepEqual(seen, [
    { at: { x: -1, y: -1 }, turn: 1 },
    { at: { x: 0, y: 0 }, turn: 2 },
    { at: { x: -1, y: 1 }, turn: 3 },
    { at: { x: -2, y: 0 }, turn: 0 },
  ])
})

test('Rotate works for a seat that is not active and while its tile is held', () => {
  const { send, tap, placement } = game()
  send(1, 'down', '84,380')
  send(1, 'move', '420,216')
  tap('120,200')
  assert.deepEqual(placement(1), { at: { x: 1, y: 0 }, turn: 1 })
  send(1, 'move', '492,144')
  send(1, 'up', '492,144')
  assert.deepEqual(placement(1), { at: { x: 0, y: 1 }, turn: 1 })
})

test('a small wobble is a tap and a longer move is a drag', () => {
  const { drag, send, targets, placement } = game()
  drag('84,700', '564,864')
  targets['564,804'] = { kind: 'tile', seat: 0, square: 0 }
  send(1, 'down', '564,804')
  send(1, 'move', '576,810')
  send(1, 'up', '576,810')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 1 })
  drag('564,804', '564,834')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 1 })
})

test('a drag that comes back to where it started does not turn the tile', () => {
  const { drag, send, targets, placement } = game()
  drag('84,700', '564,864')
  targets['564,804'] = { kind: 'tile', seat: 0, square: 0 }
  send(1, 'down', '564,804')
  send(1, 'move', '700,804')
  send(1, 'move', '564,804')
  send(1, 'up', '564,804')
  assert.deepEqual(placement(0), { at: { x: 1, y: -1 }, turn: 0 })
})

test('sliding off a button does not press it', () => {
  const { drag, placement } = game()
  drag('84,700', '564,864')
  drag('120,820', '160,820')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 0 })
})

test('cancel restores the earlier preview and its turning square', () => {
  const { drag, send, tap, targets, placement } = game()
  drag('84,700', '564,864')
  targets['636,804'] = { kind: 'tile', seat: 0, square: 1 }
  send(1, 'down', '636,804')
  send(1, 'move', '492,1000')
  tap('120,820')
  send(1, 'cancel', '492,1000')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 0 })
  tap('120,820')
  assert.deepEqual(placement(0), { at: { x: 1, y: 0 }, turn: 1 })
})

test('cancel returns a tile with no earlier preview to the tray', () => {
  const { send, placement, held } = game()
  send(1, 'down', '84,700')
  send(1, 'move', '564,864')
  send(1, 'cancel', '564,864')
  assert.equal(placement(0), undefined)
  assert.equal(held(0), undefined)
})

test('pausing cancels drags and presses but keeps previews and the claim', () => {
  const { drag, send, tap, pause, move, placement, commits } = game()
  drag('84,700', '564,864')
  tap('1064,252')
  send(2, 'down', '84,380')
  send(2, 'move', '420,216')
  send(3, 'down', '120,900')
  pause()
  send(2, 'move', '492,144')
  send(2, 'up', '492,144')
  send(3, 'up', '120,900')
  assert.deepEqual(move(0), { placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: 0 })
  assert.equal(placement(1), undefined)
  assert.deepEqual(commits, [])
})

test('a tap on an open slot sets the active seat\'s claim, and a later tap moves it', () => {
  const { drag, tap, move } = game()
  drag('84,700', '564,864')
  tap('1064,252')
  assert.equal(move(0).claim, 0)
  tap('1064,444')
  assert.equal(move(0).claim, 0, 'slot 1 is taken')
  tap('1064,636')
  assert.equal(move(0).claim, 2)
  assert.equal(move(1).claim, undefined)
})

test('the row is closed until the active seat\'s tile fits, and each tap on it is counted', () => {
  const { drag, tap, move, early } = game()
  tap('1064,252')
  drag('84,700', '492,864')
  tap('1064,252')
  tap('1064,444')
  assert.equal(move(0).claim, undefined)
  assert.equal(early(), 2, 'a taken tile does not count')
})

test('a finished turn commits the placement and claim together, then clears them', () => {
  const { drag, tap, move, commits, finish } = game()
  drag('84,700', '564,864')
  finish()
  assert.deepEqual(commits, [], 'no claim yet')
  tap('1064,636')
  finish()
  assert.deepEqual(commits, [{ seat: 0, move: { placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: 2 } }])
  assert.deepEqual(move(0), { placement: undefined, claim: undefined })
})

test('a picked turn waits while a finger is on its tile', () => {
  const { drag, tap, send, targets, settling } = game()
  drag('84,700', '564,864')
  assert.equal(settling(), undefined)
  tap('1064,252')
  assert.deepEqual(settling(), { placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: 0 })
  targets['564,804'] = { kind: 'tile', seat: 0, square: 0 }
  send(1, 'down', '564,804')
  assert.equal(settling(), undefined)
})

test('Done does nothing for a seat that is not active', () => {
  const { drag, tap, placement, commits } = game({ openSlots: [] })
  drag('84,700', '564,864')
  drag('84,380', '420,216')
  tap('120,140')
  assert.deepEqual(commits, [])
  assert.deepEqual(placement(1), { at: { x: 1, y: 0 }, turn: 0 })
})

test('a commit leaves the other seats\' previews and drags alone', () => {
  const { drag, send, tap, table, placement, commits, finish } = game()
  drag('84,700', '564,864')
  drag('84,380', '420,216')
  send(3, 'down', '1836,380')
  send(3, 'move', '1428,144')
  tap('1064,252')
  finish()
  table.active.seat = 1
  assert.equal(commits.length, 1)
  send(3, 'move', '1356,216')
  assert.deepEqual(placement(1), { at: { x: 1, y: 0 }, turn: 0 })
  assert.deepEqual(placement(2), { at: { x: 1, y: 0 }, turn: 0 })
})

test('when nothing fits, the pick also discards the tile', () => {
  const { drag, tap, commits, finish } = game({ island: noRoom })
  drag('84,700', '636,864')
  finish()
  assert.deepEqual(commits, [])
  tap('1064,252')
  finish()
  assert.deepEqual(commits, [{ seat: 0, move: { placement: undefined, claim: 0 } }])
})

test('the last placement needs Done, and a last tile with no room needs nothing', () => {
  const { drag, tap, commits, settling } = game({ openSlots: [] })
  drag('84,700', '564,864')
  tap('1064,252')
  assert.equal(settling(), undefined)
  tap('120,900')
  assert.deepEqual(commits, [{ seat: 0, move: { placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: undefined } }])
  assert.deepEqual(game({ island: noRoom, openSlots: [] }).settling(), { placement: undefined, claim: undefined })
})

test('draft taps are ignored for 300 ms after a commit', () => {
  const { drag, tap, send, table, move, commits, finish } = game()
  drag('84,700', '564,864')
  tap('1064,252')
  send(8, 'down', '1064,636')
  finish()
  assert.equal(commits.length, 1)
  table.active.seat = 1
  table.openSlots = [2]
  drag('84,380', '420,216')
  table.now = 10_299
  send(9, 'down', '1064,636')
  table.now = 10_400
  send(8, 'up', '1064,636')
  send(9, 'up', '1064,636')
  assert.equal(move(1).claim, undefined)
  table.now = 10_300
  tap('1064,636')
  assert.equal(move(1).claim, 2)
})

test('two fingers on Done commit one turn when the same seat plays next', () => {
  const { send, commits } = game({ island: noRoom, openSlots: [] })
  send(1, 'down', '120,900')
  send(2, 'down', '120,900')
  send(1, 'up', '120,900')
  send(2, 'up', '120,900')
  assert.equal(commits.length, 1)
})
