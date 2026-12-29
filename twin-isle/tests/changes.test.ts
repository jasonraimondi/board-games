import test from 'node:test'
import assert from 'node:assert/strict'
import { changesBetween } from '../src/changes.ts'
import { act, start } from '../src/match.ts'
import { createPlan, type Plan } from '../src/plan.ts'
import { cuesFor } from '../src/sound.ts'
import { tiles } from '../src/tiles.ts'
import type { Action, Match, Slot, Square, Tile } from '../src/types.ts'

const plan = createPlan()
const claimed = (slot: number): Plan => ({ ...plan, claim: { seat: 2, slot } })
const step = (match: Match, ...actions: Action[]) => {
  const after = actions.reduce(act, match)
  return { after, changes: changesBetween({ match, plan }, { match: after, plan }) }
}
const beside: Action = { kind: 'turn', placement: { at: { x: 1, y: 0 }, turn: 0 }, claim: 0 }

const opening = start(tiles, [2, 1], 5)
const playing = [{ kind: 'claim', slot: 0 }, { kind: 'claim', slot: 1 }] as const satisfies readonly Action[]
const firstTurn = playing.reduce(act, opening)

const starry: Tile = { number: 48, squares: [{ terrain: 'palms', stars: 2 }, { terrain: 'palms', stars: 1 }] }
const slot = (tile: Tile, claimedBy: Slot['claimedBy']): Slot => ({ tile, claimedBy })

test('choosing a tile is a claim, and choosing it again is not', () => {
  assert.deepEqual(changesBetween({ match: firstTurn, plan }, { match: firstTurn, plan: claimed(2) }), [{ kind: 'claimed', seat: 2, slot: 2 }])
  assert.deepEqual(changesBetween({ match: firstTurn, plan: claimed(2) }, { match: firstTurn, plan: claimed(2) }), [])
  assert.deepEqual(changesBetween({ match: firstTurn, plan: claimed(2) }, { match: firstTurn, plan: claimed(3) }), [{ kind: 'claimed', seat: 2, slot: 3 }])
})

test('a tap on the row before the own tile is placed calls the active seat', () => {
  assert.deepEqual(changesBetween({ match: firstTurn, plan }, { match: firstTurn, plan: { ...plan, earlyPicks: 1 } }), [{ kind: 'early', seat: 2 }])
})

test('the last opening claim deals the next column without moving one over', () => {
  const { changes } = step(act(opening, playing[0]), playing[1])
  assert.deepEqual(changes, [{ kind: 'dealt', hasMoved: false }, { kind: 'turn', seat: 2 }])
})

test('a placed tile reports its cells and points, then the next turn', () => {
  const match: Match = { ...firstTurn, current: [slot(starry, 2), slot(starry, 1)] }
  assert.deepEqual(step(match, beside).changes, [
    { kind: 'placed', seat: 2, cells: [{ x: 1, y: 0 }, { x: 2, y: 0 }], points: 6 },
    { kind: 'turn', seat: 1 },
  ])
})

test('the last turn of a round moves the next column over', () => {
  const { after } = step(firstTurn, beside)
  const { changes } = step(after, { ...beside, claim: 1 })
  assert.deepEqual(changes.map(change => change.kind), ['placed', 'dealt', 'turn'])
  assert.deepEqual(changes[1], { kind: 'dealt', hasMoved: true })
})

test('a tile with no room is a discard, and the last one ends the game', () => {
  const lagoon: Square = { terrain: 'lagoon', stars: 0 }
  const full = new Map([['1,0', lagoon], ['-1,0', lagoon], ['0,1', lagoon], ['0,-1', lagoon]])
  const match: Match = {
    ...firstTurn, phase: { kind: 'playing', slot: 0 }, next: [], deck: [], current: [slot(starry, 2)],
    players: [{ seat: 2, island: { size: 5, squares: full }, discards: 0 }],
  }
  assert.deepEqual(step(match, { kind: 'turn' }).changes, [{ kind: 'discarded', seat: 2 }, { kind: 'over' }])
})

test('a new game calls the first player and compares nothing with the old one', () => {
  const over: Match = { ...firstTurn, phase: { kind: 'over' } }
  assert.deepEqual(changesBetween({ plan }, { match: opening, plan }), [{ kind: 'turn', seat: 2 }])
  assert.deepEqual(changesBetween({ match: over, plan }, { match: opening, plan }), [{ kind: 'turn', seat: 2 }])
  assert.deepEqual(changesBetween({ match: over, plan }, { match: over, plan }), [])
  assert.deepEqual(changesBetween({ match: over, plan }, { plan }), [])
})

test('the turn sound waits for the placing sound, and so does the end', () => {
  const placed = { kind: 'placed', seat: 2, cells: [], points: 0 } as const
  assert.deepEqual(cuesFor([placed, { kind: 'dealt', hasMoved: true }, { kind: 'turn', seat: 1 }]), [
    { tune: 'place', after: 0 }, { tune: 'turn', after: 0.35 },
  ])
  assert.deepEqual(cuesFor([{ kind: 'discarded', seat: 1 }, { kind: 'over' }]), [
    { tune: 'discard', after: 0 }, { tune: 'end', after: 0.45 },
  ])
  assert.deepEqual(cuesFor([{ kind: 'turn', seat: 1 }]), [{ tune: 'turn', after: 0 }])
  assert.deepEqual(cuesFor([{ kind: 'claimed', seat: 1, slot: 0 }]), [{ tune: 'claim', after: 0 }])
})
