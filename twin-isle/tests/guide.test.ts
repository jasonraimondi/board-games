import test from 'node:test'
import assert from 'node:assert/strict'
import { roundNote, trayGuide, turnGuide } from '../src/guide.ts'
import { createPlan, type Plan } from '../src/plan.ts'
import { tiles } from '../src/tiles.ts'
import type { Island, Match, Player, Seat, Slot, Square, Turn } from '../src/types.ts'

const lagoon: Square = { terrain: 'lagoon', stars: 0 }
const empty: Island = { size: 5, squares: new Map() }
/** Lagoon on all four sides of the start tile, so a dunes tile fits nowhere. */
const closed: Island = { size: 5, squares: new Map([['1,0', lagoon], ['-1,0', lagoon], ['0,1', lagoon], ['0,-1', lagoon]]) }

const slot = (number: number, claimedBy?: Seat): Slot => {
  const tile = tiles[number - 1]
  assert.ok(tile)
  return { tile, claimedBy }
}
const player = (seat: Seat, island = empty): Player => ({ seat, island, discards: 0 })

/** Amber acts with tile 1, dunes and dunes. Indigo and Plum follow, and Coral has already played. */
const playing: Match = {
  phase: { kind: 'playing', slot: 1 },
  players: [player(0), player(1), player(2), player(3)],
  current: [slot(5, 0), slot(1, 1), slot(3, 2), slot(4, 3)],
  next: [slot(10, 0), slot(11), slot(12), slot(13)],
  deck: tiles.slice(0, 4),
}
const last: Match = { ...playing, next: [], deck: [] }
const stuck = (match: Match): Match => ({ ...match, players: match.players.map(({ seat }) => player(seat, seat === 1 ? closed : empty)) })
const opening: Match = { ...playing, phase: { kind: 'opening', pawns: [1, 3] }, current: [slot(1, 0), slot(2), slot(3, 2), slot(4)], next: [] }

type Tile = 'legal' | 'illegal' | 'held'
function planOf({ claim, tile, seat = 1 }: { claim?: number; tile?: Tile; seat?: Seat } = {}): Plan {
  const plan = createPlan()
  const turn: Turn = 0
  return {
    ...plan,
    claim: claim === undefined ? undefined : { seat, slot: claim },
    previews: tile === 'legal' || tile === 'illegal'
      ? new Map([[seat, { held: 0, placement: { at: { x: tile === 'legal' ? 1 : 0, y: 0 }, turn } }]]) : new Map(),
    touches: tile === 'held' ? new Map([[7, { kind: 'drag', seat, held: 0, turn, offsetY: 60, x: 0, y: 0 }]]) : new Map(),
  }
}

type Expected = { readonly action: string; readonly hint?: string; readonly say: string; readonly target?: string }
const active: readonly (readonly [string, Match, Plan, Expected])[] = [
  ['opening', opening, planOf(), { action: 'Pick a tile', say: 'Pick a tile', target: 'slots' }],
  ['opening, picked', opening, planOf({ claim: 1 }), { action: 'Picked!', hint: 'Tap another to change', say: 'Picked! Tap another to change', target: 'slots' }],
  ['tile in the tray', playing, planOf(), { action: 'Picks next', hint: 'Place your tile first', say: 'Place your tile, then pick', target: 'tile' }],
  ['tile in the hand', playing, planOf({ tile: 'held' }), { action: 'Picks next', hint: 'Place your tile first', say: 'Drop it where it fits', target: 'island' }],
  ['tile on the lighthouse, picked before', playing, planOf({ tile: 'illegal', claim: 1 }), { action: 'Picks next', hint: 'Place your tile first', say: 'It does not fit here. Rotate or move it', target: 'rotate' }],
  ['tile placed', playing, planOf({ tile: 'legal' }), { action: 'Pick a tile', say: 'Pick a tile', target: 'slots' }],
  ['placed and picked', playing, planOf({ tile: 'legal', claim: 1 }), { action: 'Picked!', hint: 'Tap another to change', say: 'Picked! Tap another to change', target: 'slots' }],
  ['last round, placed', last, planOf({ tile: 'legal' }), { action: 'Tap Done', say: 'Tap Done on your island', target: 'done' }],
  ['no room', stuck(playing), planOf(), { action: 'Pick a tile', say: 'No room for your tile. Pick a new one', target: 'slots' }],
  ['no room, picked', stuck(playing), planOf({ claim: 1 }), { action: 'Picked!', hint: 'Tap another to change', say: 'Picked! Tap another to change', target: 'slots' }],
  ['no room in the last round', stuck(last), planOf(), { action: 'No room', hint: 'The tile goes away', say: 'No room. This tile goes away' }],
]

for (const [name, match, plan, { action, hint, say, target }] of active) {
  test(`the table and the active player see one next step: ${name}`, () => {
    const moment = { match, plan, isAgain: false }
    const heading = match.phase.kind === 'opening' || match.next.length > 0 ? 'You pick' : 'Your turn'
    assert.deepEqual(trayGuide(moment, 1), { role: 'acts', heading, say, target })
    assert.deepEqual(turnGuide(moment), { seat: 1, title: 'Amber', action, hint, target, then: match === opening ? [3] : [2, 3] })
  })
}

const others: readonly (readonly [string, Match, Plan, string, string])[] = [
  ['their tile is in the tray', playing, planOf({ seat: 3 }), 'Place your tile', 'places'],
  ['their tile is in the hand', playing, planOf({ seat: 3, tile: 'held' }), 'Drop it where it fits', 'places'],
  ['their tile does not fit', playing, planOf({ seat: 3, tile: 'illegal' }), 'It does not fit here. Rotate or move it', 'places'],
  ['their tile is placed ahead', playing, planOf({ seat: 3, tile: 'legal' }), 'Placed. You pick soon', 'rests'],
  ['their last tile is placed', last, planOf({ seat: 3, tile: 'legal' }), 'Placed', 'rests'],
  ['they still have to pick', opening, planOf(), 'You pick soon', 'rests'],
]

for (const [name, match, plan, say, role] of others) {
  test(`a player who does not pick is told what they can do: ${name}`, () => {
    const guide = trayGuide({ match, plan, isAgain: false }, 3)
    assert.deepEqual(guide, { role, heading: 'Plum', say })
  })
}

test('one seat picks while every other seat may place', () => {
  const allToPlace: Match = { ...playing, phase: { kind: 'playing', slot: 0 } }
  const roles = (plan: Plan) => ([0, 1, 2, 3] as const).map(seat => trayGuide({ match: allToPlace, plan, isAgain: false }, seat).role)
  assert.deepEqual(roles(planOf()), ['acts', 'places', 'places', 'places'])
  assert.deepEqual(roles(planOf({ seat: 2, tile: 'legal' })), ['acts', 'places', 'rests', 'places'])
})

test('in the last round the table waits for everyone who still has a tile, and names one player only when one is left', () => {
  const guide = (plan: Plan) => turnGuide({ match: last, plan, isAgain: false })
  assert.deepEqual(guide(planOf()), { seat: 1, title: 'Last round', action: 'Place your tile', target: 'tile', then: [], placing: [1, 2, 3] })
  const twoPlaced = { ...planOf(), previews: new Map([...planOf({ seat: 2, tile: 'legal' }).previews, ...planOf({ seat: 3, tile: 'legal' }).previews]) }
  assert.deepEqual(guide(twoPlaced), { seat: 1, title: 'Amber', action: 'Place your tile', target: 'tile', then: [], placing: [1] })
  assert.deepEqual(trayGuide({ match: last, plan: planOf(), isAgain: false }, 1), { role: 'places', heading: 'Amber', say: 'Place your tile' })
})

test('a waiting player with no tile is told why', () => {
  const say = (match: Match) => trayGuide({ match, plan: planOf(), isAgain: false }, 0).say
  assert.equal(say(playing), 'Your next tile')
  assert.equal(say(last), 'All placed')
  assert.equal(say(opening), 'Your tile')
})

test('a waiting player with no room is told so', () => {
  const match: Match = { ...playing, current: [slot(5, 0), slot(3, 2), slot(1, 1), slot(4, 3)] }
  assert.equal(trayGuide({ match: stuck(match), plan: planOf(), isAgain: false }, 1).say, 'No room for this tile')
})

test('a second turn in a row is called out to the player and to the table', () => {
  const moment = { match: playing, plan: planOf(), isAgain: true }
  assert.equal(trayGuide(moment, 1).heading, 'Pick again')
  assert.equal(turnGuide(moment)?.title, 'Amber again')
  assert.equal(trayGuide(moment, 3).heading, 'Plum')
})

test('only the opening and the last round have a note, and two players are told about their two tiles', () => {
  const duel = (match: Match): Match => ({ ...match, players: [player(1), player(2)] })
  assert.equal(roundNote(playing, 'fingers'), undefined)
  assert.deepEqual(roundNote(opening, 'fingers'), { title: 'Opening', text: 'Everyone picks one tile. The order is random.' })
  assert.deepEqual(roundNote(duel(opening), 'fingers'), { title: 'Opening', text: 'Everyone picks two tiles. The order is random.' })
  assert.deepEqual(roundNote(last, 'fingers'), { title: 'Last round', text: 'Place your last tile. There is nothing left to pick.' })
  assert.deepEqual(roundNote(duel(last), 'fingers'), { title: 'Last round', text: 'Place your last tiles. There is nothing left to pick.' })
  assert.equal(roundNote(duel(opening), 'pieces')?.text, 'Everyone picks two tiles, one with each Piece. The order is random.')
  assert.equal(roundNote(last, 'pieces')?.text, 'Place your last tile. Take your Pieces off the row now.')
  assert.equal(roundNote({ ...last, phase: { kind: 'over' } }, 'fingers'), undefined)
})

test('nobody is waited for when the match is over', () => {
  assert.equal(turnGuide({ match: { ...last, phase: { kind: 'over' } }, plan: planOf(), isAgain: false }), undefined)
})

test('a tile that nobody picked is not in the order of the next turns', () => {
  const match: Match = { ...playing, phase: { kind: 'playing', slot: 0 }, current: [slot(1, 1), slot(3), slot(4, 3), slot(5, 0)] }
  assert.deepEqual(turnGuide({ match, plan: planOf(), isAgain: false })?.then, [3, 0])
})
