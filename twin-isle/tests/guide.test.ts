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

const active: readonly (readonly [string, Match, Plan, { say: string; target: string; missing?: string }, string])[] = [
  ['opening', opening, planOf(), { say: 'Claim one of the open tiles', target: 'slots', missing: 'Claim a tile first' }, 'claiming a tile'],
  ['opening, claimed', opening, planOf({ claim: 1 }), { say: 'Tap Done, or claim another', target: 'done', missing: undefined }, 'claiming a tile'],
  ['tile in the tray', playing, planOf(), { say: 'Drag this onto your island', target: 'tile', missing: 'Place your tile first' }, 'placing a tile'],
  ['tile in the tray, claimed early', playing, planOf({ claim: 1 }), { say: 'Drag this onto your island', target: 'tile', missing: 'Place your tile first' }, 'placing a tile'],
  ['tile in the hand', playing, planOf({ tile: 'held' }), { say: 'Drop it where it fits', target: 'island', missing: 'Place your tile first' }, 'placing a tile'],
  ['tile on the lighthouse', playing, planOf({ tile: 'illegal', claim: 1 }), { say: 'It does not fit here. Rotate or move it', target: 'rotate', missing: 'Fix your tile first' }, 'placing a tile'],
  ['tile placed', playing, planOf({ tile: 'legal' }), { say: 'Now claim your next tile', target: 'slots', missing: 'Claim a tile first' }, 'claiming a tile'],
  ['placed and claimed', playing, planOf({ tile: 'legal', claim: 1 }), { say: 'All set. Tap Done', target: 'done', missing: undefined }, 'finishing the turn'],
  ['last round', last, planOf(), { say: 'Drag this onto your island', target: 'tile', missing: 'Place your tile first' }, 'placing a tile'],
  ['last round, placed', last, planOf({ tile: 'legal' }), { say: 'All set. Tap Done', target: 'done', missing: undefined }, 'finishing the turn'],
  ['no room', stuck(playing), planOf(), { say: 'No room. Claim your next tile', target: 'slots', missing: 'Claim, then discard' }, 'claiming a tile'],
  ['no room, claimed', stuck(playing), planOf({ claim: 1 }), { say: 'No room. Tap Discard', target: 'done', missing: undefined }, 'discarding a tile'],
  ['no room in the last round', stuck(last), planOf(), { say: 'No room. Tap Discard', target: 'done', missing: undefined }, 'discarding a tile'],
]

for (const [name, match, plan, tray, doing] of active) {
  test(`the active player sees one next step: ${name}`, () => {
    const moment = { match, plan, isAgain: false }
    assert.deepEqual(trayGuide(moment, 1), { heading: 'Your turn', ...tray })
    assert.deepEqual(turnGuide(moment), { seat: 1, title: 'Amber’s turn', doing, target: tray.target })
    assert.equal(trayGuide(moment, 3).missing, `Amber is ${doing}`)
  })
}

const waiting: readonly (readonly [string, Match, Plan, string])[] = [
  ['their tile is in the tray', playing, planOf({ seat: 3 }), 'You can place this now'],
  ['their tile is in the hand', playing, planOf({ seat: 3, tile: 'held' }), 'Drop it where it fits'],
  ['their tile does not fit', playing, planOf({ seat: 3, tile: 'illegal' }), 'It does not fit here. Rotate or move it'],
  ['their tile is placed ahead', playing, planOf({ seat: 3, tile: 'legal' }), 'Ready for your turn'],
  ['their pawn is not drawn yet', opening, planOf(), 'Your pawn is still to come'],
]

for (const [name, match, plan, say] of waiting) {
  test(`a waiting player is told what they can do: ${name}`, () => {
    const guide = trayGuide({ match, plan, isAgain: false }, 3)
    assert.deepEqual([guide.heading, guide.say, guide.target], ['Plum', say, undefined])
  })
}

test('a waiting player with no tile is told why', () => {
  const say = (match: Match) => trayGuide({ match, plan: planOf(), isAgain: false }, 0).say
  assert.equal(say(playing), 'Placed. Wait for the next round')
  assert.equal(say(last), 'All your tiles are placed')
  assert.equal(say(opening), 'Claimed. Wait for the others')
})

test('a waiting player with no room is told to discard on their turn', () => {
  const match: Match = { ...playing, current: [slot(5, 0), slot(3, 2), slot(1, 1), slot(4, 3)] }
  assert.equal(trayGuide({ match: stuck(match), plan: planOf(), isAgain: false }, 1).say, 'No room. Discard it on your turn')
})

test('a second turn in a row is called out to the player and to the table', () => {
  const moment = { match: playing, plan: planOf(), isAgain: true }
  assert.equal(trayGuide(moment, 1).heading, 'Go again')
  assert.equal(turnGuide(moment)?.title, 'Amber goes again')
  assert.equal(trayGuide(moment, 3).heading, 'Plum')
})

test('only the opening and the last round have a note, and two players are told about their two pawns', () => {
  const duel = (match: Match): Match => ({ ...match, players: [player(1), player(2)] })
  assert.equal(roundNote(playing), undefined)
  assert.deepEqual(roundNote(opening), { title: 'Opening', text: 'Pawns are drawn in random order. Each claims one tile.' })
  assert.deepEqual(roundNote(duel(opening)), { title: 'Opening', text: 'Pawns are drawn in random order. Each claims one tile. You have two each.' })
  assert.deepEqual(roundNote(last), { title: 'Last round', text: 'Place your last tile. There is nothing left to claim.' })
  assert.deepEqual(roundNote(duel(last)), { title: 'Last round', text: 'Place your last tiles. There is nothing left to claim.' })
  assert.equal(roundNote({ ...last, phase: { kind: 'over' } }), undefined)
})

test('nobody is waited for when the match is over', () => {
  assert.equal(turnGuide({ match: { ...last, phase: { kind: 'over' } }, plan: planOf(), isAgain: false }), undefined)
})
