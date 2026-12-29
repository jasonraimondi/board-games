import type { App } from './app.ts'
import { cellOf, score } from './island.ts'
import { turnOf } from './match.ts'
import type { Cell, Match, Player, Seat } from './types.ts'

export type Change =
  | { readonly kind: 'claimed'; readonly seat: Seat; readonly slot: number }
  | { readonly kind: 'placed'; readonly seat: Seat; readonly cells: readonly Cell[]; readonly points: number }
  | { readonly kind: 'discarded'; readonly seat: Seat }
  /** A new next column was dealt. After the opening, the old one also moved over to become the current one. */
  | { readonly kind: 'dealt'; readonly hasMoved: boolean }
  | { readonly kind: 'turn'; readonly seat: Seat }
  /** Someone tapped the row while this seat still had to place its tile. */
  | { readonly kind: 'early'; readonly seat: Seat }
  /** A seat's Piece became known. */
  | { readonly kind: 'took'; readonly seat: Seat }
  /** The active seat's Piece came onto an open tile, which it has not picked yet. */
  | { readonly kind: 'aimed'; readonly seat: Seat }
  | { readonly kind: 'over' }

type Moment = Pick<App, 'match' | 'plan'> & Partial<Pick<App, 'pieces'>>

export const changesBetween = (before: Moment, after: Moment): readonly Change[] =>
  before === after ? [] : [...pieceChanges(before, after), ...matchChanges(before, after)]

function pieceChanges(before: Moment, { match, plan, pieces }: Moment): readonly Change[] {
  if (!pieces || pieces === before.pieces) return []
  const took = [...pieces.owners].flatMap(([seat, glyph]): readonly Change[] =>
    before.pieces?.owners.get(seat) === glyph ? [] : [{ kind: 'took', seat }])
  const seat = match && turnOf(match)?.seat
  const slot = pieces.aim?.slot
  const isAimed = slot !== undefined && slot !== before.pieces?.aim?.slot && slot !== plan.claim?.slot
  return seat !== undefined && isAimed ? [...took, { kind: 'aimed', seat }] : took
}

function matchChanges(before: Moment, after: Moment): readonly Change[] {
  if (!after.match) return []
  if (!before.match || before.match.phase.kind === 'over') return after.match === before.match ? [] : turnChange(after.match)
  const active = turnOf(after.match)?.seat
  return [
    ...(after.plan.earlyPicks > before.plan.earlyPicks && active !== undefined ? [{ kind: 'early', seat: active } as const] : []),
    ...claimChange(before, after),
    ...after.match.players.flatMap((player, index) => playerChange(before.match?.players[index], player)),
    ...columnChange(before.match, after.match),
    ...(before.match.phase === after.match.phase ? [] : turnChange(after.match)),
  ]
}

function claimChange(before: Moment, { plan: { claim } }: Moment): readonly Change[] {
  const previous = before.plan.claim
  if (!claim || (claim.seat === previous?.seat && claim.slot === previous.slot)) return []
  return [{ kind: 'claimed', ...claim }]
}

function playerChange(before: Player | undefined, { seat, island, discards }: Player): readonly Change[] {
  if (!before) return []
  if (discards > before.discards) return [{ kind: 'discarded', seat }]
  if (island === before.island) return []
  const cells = [...island.squares.keys()].filter(key => !before.island.squares.has(key)).map(cellOf)
  return [{ kind: 'placed', seat, cells, points: score(island) - score(before.island) }]
}

function columnChange(before: Match, after: Match): readonly Change[] {
  if (after.phase.kind !== 'playing') return []
  if (before.phase.kind === 'opening') return [{ kind: 'dealt', hasMoved: false }]
  return before.current === after.current ? [] : [{ kind: 'dealt', hasMoved: true }]
}

function turnChange(match: Match): readonly Change[] {
  const turn = turnOf(match)
  return [turn ? { kind: 'turn', seat: turn.seat } : { kind: 'over' }]
}
