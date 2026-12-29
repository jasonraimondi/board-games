import { bounds, cellsOf, isLegal } from './island.ts'
import { contains, doneArea, draftSlots, isTurned, seatAreas, tableToCell, type Column, type Point, type Rect } from './layout.ts'
import { tileToPlace, turnOf } from './match.ts'
import { dragOf, moveOf, type Plan, type Table, type Target } from './plan.ts'
import type { Match, Player, Seat, Slot, Tile } from './types.ts'

const openIn = (column: readonly Slot[]) =>
  column.flatMap((slot, index) => slot.claimedBy === undefined ? [index] : [])

/** The column the active pawn claims from: the current one in the opening, then the next one. */
export const claimColumn = ({ phase }: Match) => phase.kind === 'opening' ? 'current' : 'next'

/** The two sides of the row take turns, so a tile that was picked never moves under its Piece. */
export function sideOf({ deck, next }: Match, column: 'current' | 'next'): Column {
  const columnsToCome = deck.length / 4 + (next.length > 0 ? 1 : 0)
  return (columnsToCome % 2 === 1) === (column === 'current') ? 'left' : 'right'
}

export const slotAreas = (match: Match, column: 'current' | 'next') => draftSlots[sideOf(match, column)]

export type Claimed = { readonly tile: Tile; readonly area: Rect }

/** The tiles that a seat has picked and not placed for good, in the order of its turns. Its Pieces belong on them. */
export function claimedTiles(match: Match, seat: Seat): readonly Claimed[] {
  const { phase } = match
  const from = phase.kind === 'playing' ? phase.slot : 0
  return (['current', 'next'] as const).flatMap(column =>
    match[column].flatMap(({ tile, claimedBy }, index): readonly Claimed[] => {
      const area = slotAreas(match, column)[index]
      return !area || claimedBy !== seat || column === 'current' && index < from ? [] : [{ tile, area }]
    }))
}

export function turnState(match: Match): Pick<Table, 'active' | 'openSlots'> {
  const turn = turnOf(match)
  const player = match.players.find(({ seat }) => seat === turn?.seat)
  if (!turn || !player) return { openSlots: [] }
  return { active: { ...turn, island: player.island }, openSlots: openIn(match[claimColumn(match)]) }
}

/** Only a placement in the last round waits for a button. Every other turn ends with a pick. */
export function doneButton(match: Match, plan: Plan): { readonly seat: Seat; readonly area: Rect } | undefined {
  const turn = turnOf(match)
  if (!turn?.tile || match.next.length > 0 || dragOf(plan, turn.seat)) return
  const { placement } = moveOf(plan, turn.seat)
  const island = match.players.find(({ seat }) => seat === turn.seat)?.island
  if (!island || !placement || !isLegal(island, turn.tile, placement)) return
  return { seat: turn.seat, area: doneArea(turn.seat, island, placement) }
}

export function tableOf(match: Match, plan: Plan, { now, canFingerPick }: Pick<Table, 'now' | 'canFingerPick'>): Table {
  const cellIn = ({ seat, island }: Player, point: Point) =>
    contains(seatAreas[seat].island, point)
      ? tableToCell({ seat, size: island.size, bounds: bounds(island) }, point) : undefined

  function seatTarget(player: Player, point: Point): Target | undefined {
    const { seat } = player
    const { well, rotate } = seatAreas[seat]
    if (contains(rotate, point)) return { kind: 'rotate', seat }
    if (!tileToPlace(match, seat)) return
    const { placement } = moveOf(plan, seat)
    if (!placement) {
      if (!contains(well, point)) return
      const isLeftHalf = point.x < well.x + well.width / 2
      return { kind: 'tile', seat, square: isLeftHalf === isTurned(seat) ? 1 : 0 }
    }
    const cell = cellIn(player, point)
    const square = cellsOf(placement).findIndex(({ x, y }) => x === cell?.x && y === cell.y)
    return square < 0 ? undefined : { kind: 'tile', seat, square: square === 0 ? 0 : 1 }
  }

  return {
    ...turnState(match),
    canFingerPick,
    now,
    cellAt(seat, x, y) {
      const player = match.players.find(player => player.seat === seat)
      return player && cellIn(player, { x, y })
    },
    targetAt(x, y) {
      const slot = slotAreas(match, claimColumn(match)).findIndex(area => contains(area, { x, y }))
      if (slot >= 0) return { kind: 'slot', slot }
      const done = doneButton(match, plan)
      if (done && contains(done.area, { x, y })) return { kind: 'done', seat: done.seat }
      for (const player of match.players) {
        const target = seatTarget(player, { x, y })
        if (target) return target
      }
    },
  }
}
