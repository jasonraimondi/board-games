import test from 'node:test'
import assert from 'node:assert/strict'
import { advance, cancelAll, createApp, receive, type App } from '../src/app.ts'
import type { Contact } from '../src/contacts.ts'
import { start } from '../src/match.ts'
import { dragOf, moveOf } from '../src/plan.ts'
import { tiles } from '../src/tiles.ts'
import type { Island, Match, Seat } from '../src/types.ts'

type Spot = readonly [x: number, y: number]

const current: readonly Spot[] = [[856, 252], [856, 444], [856, 636], [856, 828]]
const next: readonly Spot[] = [[1064, 252], [1064, 444], [1064, 636], [1064, 828]]
const rotateSouthWest: Spot = [120, 908]
/** Beside the tile that every last-round test here places at 1,0 and 2,0. */
const doneSouthWest: Spot = [600, 876]
const southNewGame: Spot = [936, 1048]
const corner: Record<Seat, Spot> = { 0: [492, 276], 1: [1428, 276], 2: [492, 804], 3: [1428, 804] }
const south = {
  five: [860, 784], seven: [1060, 784], centered: [960, 856], complete: [960, 924], start: [1004, 1004], sound: [804, 1012], soundInPlay: [804, 1048],
  keep: [492, 816], end: [492, 928], again: [924, 1012], change: [1080, 1012],
} as const satisfies Record<string, Spot>
const north = (spot: Spot): Spot => [1920 - spot[0], 1080 - spot[1]]

/** The deck is the 48 tiles in number order, so tiles 1 to 4 open the game. */
function play(pawns: readonly Seat[] = [2, 1], size: Island['size'] = 5) {
  return drive(createApp(start(tiles, pawns, size)))
}

function drive(app: App) {
  let now = 1000
  const send = (id: number, phase: Contact['phase'], [x, y]: Spot) => {
    app = receive(app, { id, phase, x, y }, { now, random: () => 0.5 })
  }
  return {
    send,
    get app() { return app },
    get match() {
      assert.ok(app.match, 'on the start screen')
      return app.match
    },
    wait: (ms = 300) => { now += ms },
    pause() { app = cancelAll(app, now) },
    /** Lets time pass and the game's own clock ring. */
    later(ms: number) {
      now += ms
      app = advance(app, now)
    },
    tap(spot: Spot, id = 9) {
      send(id, 'down', spot)
      send(id, 'up', spot)
    },
    drag(from: Spot, to: Spot, id = 1) {
      send(id, 'down', from)
      send(id, 'move', to)
      send(id, 'up', to)
    },
    placement: (seat: Seat) => moveOf(app.plan, seat).placement,
    claim: (seat: Seat) => moveOf(app.plan, seat).claim,
  }
}

function playing() {
  const game = play()
  game.tap(current[0]!)
  game.later(2000)
  game.wait()
  game.tap(current[1]!)
  game.later(2000)
  game.wait()
  return game
}

test('a pick ends the turn after two seconds, and another tap in that time changes it and starts them again', () => {
  const game = play()
  game.tap(current[3]!)
  game.later(1999)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(current[2]!)
  game.later(1999)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.later(1)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [1] })
  assert.deepEqual(game.match.current.map(({ claimedBy }) => claimedBy), [undefined, undefined, 2, undefined])
})

test('nothing is picked by waiting, and a taken tile cannot be picked', () => {
  const game = play()
  game.later(60_000)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(current[2]!)
  game.later(2000)
  game.wait()
  game.tap(current[2]!)
  assert.equal(game.claim(1), undefined)
})

test('after the opening, a tile comes from the next column, and only when the own tile is placed', () => {
  const game = playing()
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
  game.tap(next[3]!)
  assert.equal(game.claim(2), undefined)
  assert.equal(game.app.plan.earlyPicks, 1)
  game.drag([84, 688], [564, 864])
  game.tap(current[3]!)
  assert.equal(game.claim(2), undefined)
  game.tap(next[3]!)
  assert.equal(game.claim(2), 3)
})

test('a tile dragged beside the start tile is placed on the island by the pick', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 0 })
  game.tap(next[1]!)
  game.later(2000)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 1 })
  assert.deepEqual([...game.match.players[1]!.island.squares.keys()], ['1,0', '2,0'])
})

test('the left half of a north well holds the second square, which its player sees on the right', () => {
  const game = playing()
  game.drag([1760, 392], [1356, 216])
  assert.deepEqual(game.placement(1), { at: { x: 0, y: 0 }, turn: 0 })
  const other = playing()
  other.drag([1840, 392], [1356, 216])
  assert.deepEqual(other.placement(1), { at: { x: 1, y: 0 }, turn: 0 })
})

test('a tile on the start tile does not end the turn', () => {
  const game = playing()
  game.drag([84, 688], [492, 864])
  assert.deepEqual(game.placement(2), { at: { x: 0, y: 0 }, turn: 0 })
  game.tap(next[1]!)
  game.later(2000)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
})

test('a preview can be tapped to turn it and dragged again by its second square', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  game.tap([564, 804])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 1 })
  game.tap(rotateSouthWest)
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 2 })
  game.drag([492, 804], [420, 792])
  assert.deepEqual(game.placement(2), { at: { x: 0, y: -1 }, turn: 2 })
})

test('after a commit moves the island, later contacts in the same frame use its new position', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  game.tap(next[0]!)
  game.later(2000)
  game.wait()
  game.drag([1840, 392], [1356, 216])
  game.tap(next[1]!)
  game.later(2000)
  game.drag([84, 688], [492, 936])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 1 }, turn: 0 })
})

test('pausing drops a drag and a half-made button tap but keeps the preview', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  game.send(1, 'down', [564, 804])
  game.send(1, 'move', [420, 700])
  game.send(2, 'down', southNewGame)
  game.pause()
  game.send(1, 'up', [420, 700])
  game.send(2, 'up', southNewGame)
  assert.equal(dragOf(game.app.plan, 2), undefined)
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 0 })
  assert.equal(game.app.asking, undefined)
})

test('an open question covers one island and not the row, others go on, and Keep playing keeps the game', () => {
  const game = playing()
  game.tap(southNewGame)
  assert.equal(game.app.asking, 'south')
  game.tap([492, 700])
  assert.equal(game.app.asking, 'south')
  game.drag([1836, 392], [1356, 216])
  game.tap(south.keep)
  assert.equal(game.app.asking, undefined)
  assert.deepEqual(game.placement(1), { at: { x: 1, y: 0 }, turn: 0 })
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
})

test('a new game in the middle of a match needs a second, different tap, from either side', () => {
  for (const at of [(spot: Spot) => spot, north]) {
    const game = playing()
    game.tap(at(southNewGame))
    game.tap(at(southNewGame))
    assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
    game.tap(at(south.end))
    assert.equal(game.app.match, undefined)
    assert.deepEqual(game.app.setup.seats, [1, 2])
  }
})

test('sliding off a button does not press it', () => {
  const game = play()
  game.send(1, 'down', southNewGame)
  game.send(1, 'up', [960, 900])
  assert.equal(game.app.asking, undefined)
})

test('four players can sit at the same moment, and a second tap leaves', () => {
  const game = drive(createApp())
  for (const seat of [3, 0, 2, 1] as const) game.send(seat, 'down', corner[seat])
  for (const seat of [0, 1, 2, 3] as const) game.send(seat, 'up', corner[seat])
  assert.deepEqual(game.app.setup.seats, [0, 1, 2, 3])
  game.tap(corner[1])
  assert.deepEqual(game.app.setup.seats, [0, 2, 3])
})

test('Start needs two players', () => {
  const game = drive(createApp())
  game.tap(south.start)
  game.tap(corner[3])
  game.tap(south.start)
  assert.equal(game.app.match, undefined)
  game.tap(corner[2])
  game.tap(south.start)
  assert.deepEqual(game.match.players.map(({ seat, island }) => [seat, island.size]), [[2, 5], [3, 5]])
})

test('the far side can set up the 7×7 game with bonuses', () => {
  const game = drive(createApp())
  game.tap(corner[0])
  game.tap(corner[1])
  for (const spot of [south.seven, south.centered, south.complete, south.complete, south.start]) game.tap(north(spot))
  assert.deepEqual(game.app.setup.bonuses, { centered: true, complete: false })
  assert.deepEqual(game.match.players.map(({ seat, island }) => [seat, island.size]), [[0, 7], [1, 7]])
})

test('a double tap on Start does not ask for a new game', () => {
  const game = drive(createApp())
  const startOverNewGame: Spot = [1004, 1040]
  game.tap(corner[0])
  game.tap(corner[1])
  game.tap(startOverNewGame)
  game.wait(299)
  game.tap(startOverNewGame)
  assert.equal(game.app.asking, undefined)
  game.wait(1)
  game.tap(startOverNewGame)
  assert.equal(game.app.asking, 'south')
})

test('two hands on Start deal one game', () => {
  const game = drive(createApp())
  game.tap(corner[0])
  game.tap(corner[1])
  game.send(1, 'down', south.start)
  game.send(2, 'down', north(south.start))
  game.send(1, 'up', south.start)
  const dealt = game.match
  game.send(2, 'up', north(south.start))
  assert.equal(game.match, dealt)
})

/** One tile each is left, and it fits beside the start tile. */
function lastTurn() {
  const opened = start(tiles, [2, 1], 5)
  const [first, second] = tiles
  assert.ok(first && second)
  const match: Match = {
    ...opened, phase: { kind: 'playing', slot: 1 }, deck: [],
    current: [{ tile: first, claimedBy: 1 }, { tile: second, claimedBy: 2 }],
  }
  const game = drive(createApp(match))
  game.drag([84, 688], [564, 864])
  return game
}

test('Done beside the last tile opens the end screen and drops a half-made New game tap', () => {
  const game = lastTurn()
  game.send(5, 'down', southNewGame)
  game.tap(doneSouthWest)
  assert.deepEqual(game.match.phase, { kind: 'over' })
  game.send(5, 'up', southNewGame)
  assert.equal(game.app.asking, undefined)
})

test('Play again keeps the seats and settings, and Start screen goes back to change them', () => {
  const game = lastTurn()
  game.tap(doneSouthWest)
  game.wait(299)
  game.tap(south.again)
  assert.deepEqual(game.match.phase, { kind: 'over' })
  game.wait(1)
  game.tap(south.again)
  assert.equal(game.match.phase.kind, 'opening')
  assert.deepEqual(game.match.players.map(({ seat, island }) => [seat, island.squares.size]), [[1, 0], [2, 0]])

  const other = lastTurn()
  other.tap(doneSouthWest)
  other.wait()
  other.tap(north(south.change))
  assert.equal(other.app.match, undefined)
  assert.deepEqual(other.app.setup.seats, [1, 2])
})

test('muting works during a drag and does not let go of the tile', () => {
  const game = playing()
  game.send(1, 'down', [84, 688])
  game.send(1, 'move', [564, 864])
  game.tap(south.soundInPlay)
  assert.equal(game.app.isMuted, true)
  assert.equal(dragOf(game.app.plan, 2)?.seat, 2)
  game.tap(north(south.soundInPlay))
  assert.equal(game.app.isMuted, false)
})

test('a seat whose two pawns act in a row goes again, and the next seat does not', () => {
  const game = play([2, 2, 1])
  assert.equal(game.app.isAgain, false)
  game.tap(current[0]!)
  game.later(2000)
  assert.equal(game.app.isAgain, true)
  game.wait()
  game.tap(current[1]!)
  assert.equal(game.app.isAgain, true)
  game.later(2000)
  assert.equal(game.app.isAgain, false)
})

test('moving the placed tile after the pick stops the clock until it is let go, and then gives the whole time again', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  game.tap(next[1]!)
  game.later(1500)
  game.send(1, 'down', [564, 804])
  game.later(5000)
  game.send(1, 'move', [564, 924])
  game.later(5000)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
  game.send(1, 'up', [492, 924])
  game.later(1999)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
  game.later(1)
  assert.deepEqual([...game.match.players[1]!.island.squares.keys()], ['0,1', '1,1'])
})

test('a pause and an open question give a pick its whole time again', () => {
  const game = play()
  game.tap(current[0]!)
  game.later(1500)
  game.pause()
  game.later(1999)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(southNewGame)
  game.later(10_000)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(south.keep)
  game.later(1999)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.later(1)
  assert.deepEqual(game.match.phase, { kind: 'opening', pawns: [1] })
})

test('a last placement waits for Done, however long it takes', () => {
  const game = lastTurn()
  game.later(600_000)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 1 })
})

test('a last tile with no room goes away by itself after four seconds', () => {
  const lagoon = { terrain: 'lagoon', stars: 0 } as const
  const [dunes] = tiles
  assert.ok(dunes)
  const squares = new Map([['1,0', lagoon], ['-1,0', lagoon], ['0,1', lagoon], ['0,-1', lagoon]])
  const game = drive(createApp({
    phase: { kind: 'playing', slot: 0 }, next: [], deck: [], current: [{ tile: dunes, claimedBy: 2 }],
    players: [{ seat: 2, island: { size: 5, squares }, discards: 0 }],
  }))
  game.pause()
  game.later(3999)
  assert.deepEqual(game.match.phase, { kind: 'playing', slot: 0 })
  game.later(1)
  assert.deepEqual(game.match.phase, { kind: 'over' })
  assert.equal(game.match.players[0]!.discards, 1)
})
