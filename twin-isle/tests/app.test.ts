import test from 'node:test'
import assert from 'node:assert/strict'
import { cancelAll, createApp, receive } from '../src/app.ts'
import type { Contact } from '../src/contacts.ts'
import { start } from '../src/match.ts'
import { dragOf, moveOf } from '../src/plan.ts'
import { tiles } from '../src/tiles.ts'
import type { Island, Seat } from '../src/types.ts'

type Spot = readonly [x: number, y: number]

const current: readonly Spot[] = [[856, 288], [856, 456], [856, 624], [856, 792]]
const next: readonly Spot[] = [[1064, 288], [1064, 456], [1064, 624], [1064, 792]]
const done: Record<Seat, Spot> = { 0: [120, 164], 1: [1800, 164], 2: [120, 916], 3: [1800, 916] }
const rotateSouthWest: Spot = [120, 820]
const southMenu: Spot = [960, 1012]

/** The deck is the 48 tiles in number order, so tiles 1 to 4 open the game. */
function play(pawns: readonly Seat[] = [2, 1], size: Island['size'] = 5) {
  let app = createApp(start(tiles, pawns, size))
  let now = 1000
  const send = (id: number, phase: Contact['phase'], [x, y]: Spot) => {
    app = receive(app, { id, phase, x, y }, { now, random: () => 0.5 })
  }
  return {
    send,
    get app() { return app },
    wait: (ms = 300) => { now += ms },
    pause() { app = cancelAll(app) },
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
  game.tap(done[2])
  game.wait()
  game.tap(current[1]!)
  game.tap(done[1])
  game.wait()
  return game
}

test('an opening claim is pending until its own seat taps Done, then the next pawn claims', () => {
  const game = play()
  game.tap(current[3]!)
  game.tap(current[2]!)
  game.tap(done[1])
  assert.deepEqual(game.app.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(done[2])
  assert.deepEqual(game.app.match.phase, { kind: 'opening', pawns: [1] })
  assert.deepEqual(game.app.match.current.map(({ claimedBy }) => claimedBy), [undefined, undefined, 2, undefined])
})

test('Done claims nothing in the opening before a tile is tapped, and a taken tile cannot be claimed', () => {
  const game = play()
  game.tap(done[2])
  assert.deepEqual(game.app.match.phase, { kind: 'opening', pawns: [2, 1] })
  game.tap(current[2]!)
  game.tap(done[2])
  game.wait()
  game.tap(current[2]!)
  assert.equal(game.claim(1), undefined)
})

test('the last opening claim moves claiming to the next column', () => {
  const game = playing()
  assert.deepEqual(game.app.match.phase, { kind: 'playing', slot: 0 })
  game.tap(current[3]!)
  assert.equal(game.claim(2), undefined)
  game.tap(next[3]!)
  assert.equal(game.claim(2), 3)
})

test('a tile dragged beside the start tile is placed and scored on the island by Done', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 0 })
  game.tap(next[1]!)
  game.tap(done[2])
  assert.deepEqual(game.app.match.phase, { kind: 'playing', slot: 1 })
  assert.deepEqual([...game.app.match.players[1]!.island.squares.keys()], ['1,0', '2,0'])
})

test('the left half of a north well holds the second square, which its player sees on the right', () => {
  const game = playing()
  game.drag([1760, 392], [1356, 216])
  assert.deepEqual(game.placement(1), { at: { x: 0, y: 0 }, turn: 0 })
  const other = playing()
  other.drag([1840, 392], [1356, 216])
  assert.deepEqual(other.placement(1), { at: { x: 1, y: 0 }, turn: 0 })
})

test('Done refuses a placement on the start tile', () => {
  const game = playing()
  game.drag([84, 688], [492, 864])
  assert.deepEqual(game.placement(2), { at: { x: 0, y: 0 }, turn: 0 })
  game.tap(next[1]!)
  game.tap(done[2])
  assert.deepEqual(game.app.match.phase, { kind: 'playing', slot: 0 })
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
  game.tap(done[2])
  game.wait()
  game.drag([1840, 392], [1356, 216])
  game.tap(next[1]!)
  game.tap(done[1])
  game.drag([84, 688], [492, 936])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 1 }, turn: 0 })
})

test('pausing drops a drag and a half-made menu tap but keeps the preview', () => {
  const game = playing()
  game.drag([84, 688], [564, 864])
  game.send(1, 'down', [564, 804])
  game.send(1, 'move', [420, 700])
  game.send(2, 'down', southMenu)
  game.pause()
  game.send(1, 'up', [420, 700])
  game.send(2, 'up', southMenu)
  assert.equal(dragOf(game.app.plan, 2), undefined)
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 0 })
  assert.equal(game.app.menu, undefined)
})

test('the menu starts the chosen game, and its last tap does not reach the draft beneath', () => {
  const game = playing()
  game.tap(southMenu)
  assert.equal(game.app.menu, 'south')
  game.tap([960, 660])
  assert.equal(game.app.menu, undefined)
  assert.deepEqual(game.app.match.players.map(({ seat, island }) => [seat, island.size]), [[1, 7], [2, 7]])
  game.tap(current[2]!)
  assert.deepEqual([game.claim(1), game.claim(2)], [undefined, undefined])
})

test('the north menu runs the other way up', () => {
  const game = play()
  game.tap([960, 68])
  assert.equal(game.app.menu, 'north')
  game.tap([960, 728])
  assert.deepEqual(game.app.match.players.map(({ seat, island }) => [seat, island.size]), [[1, 5], [2, 5]])
})

test('an open menu covers the draft but not the islands, and closing it keeps the game', () => {
  const game = playing()
  game.tap(southMenu)
  game.tap([1140, 288])
  assert.equal(game.claim(2), undefined)
  game.drag([84, 688], [564, 864])
  assert.deepEqual(game.placement(2), { at: { x: 1, y: 0 }, turn: 0 })
  game.tap([960, 772])
  assert.equal(game.app.menu, undefined)
  assert.deepEqual(game.app.match.phase, { kind: 'playing', slot: 0 })
})

test('sliding off a menu button does not press it', () => {
  const game = play()
  game.send(1, 'down', southMenu)
  game.send(1, 'up', [960, 900])
  assert.equal(game.app.menu, undefined)
})
