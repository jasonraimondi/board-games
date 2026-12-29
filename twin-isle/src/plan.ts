import type { Contact } from './contacts.ts'
import { cellsOf, isLegal, legalPlacements } from './island.ts'
import type { Cell, Island, Placement, Seat, Tile, Turn } from './types.ts'

export type Move = { readonly placement?: Placement; readonly claim?: number }
export type Commit = { readonly seat: Seat; readonly move: Move }

/** Which of a tile's two squares. */
export type SquareIndex = 0 | 1

export type Target =
  /** The seat's tile, wherever it is drawn: in the tray or as a preview. */
  | { readonly kind: 'tile'; readonly seat: Seat; readonly square: SquareIndex }
  | { readonly kind: 'rotate' | 'done'; readonly seat: Seat }
  | { readonly kind: 'slot'; readonly slot: number }

export type Table = {
  readonly targetAt: (x: number, y: number) => Target | undefined
  /** Undefined outside the seat's island window. */
  readonly cellAt: (seat: Seat, x: number, y: number) => Cell | undefined
  /** Absent when the match is over. `tile` is absent in the opening, when the seat only claims. */
  readonly active?: { readonly seat: Seat; readonly tile?: Tile; readonly island: Island }
  /** Open slots in the column being claimed from. Empty in the last round. */
  readonly openSlots: readonly number[]
  /** False while the active seat has a Piece to pick with. */
  readonly canFingerPick: boolean
  readonly now: number
}

/** `x` and `y` are the table pixel at the middle of the held square. */
export type Drag = {
  readonly kind: 'drag'
  readonly seat: Seat
  readonly held: SquareIndex
  readonly turn: Turn
  readonly offsetY: number
  readonly x: number
  readonly y: number
  readonly cell?: Cell
}
type Press = { readonly kind: 'press'; readonly target: Target; readonly x: number; readonly y: number }
type Preview = { readonly placement: Placement; readonly held: SquareIndex }

export type Plan = {
  readonly previews: ReadonlyMap<Seat, Preview>
  readonly claim?: { readonly seat: Seat; readonly slot: number }
  readonly touches: ReadonlyMap<number, Press | Drag>
  readonly draftOpensAt: number
  /** How often a tile in the row was tapped before the active seat could pick. */
  readonly earlyPicks: number
}

const dragThreshold = 20
const fingerOffset = 60
const tableMiddleY = 540
const draftPauseMs = 300

const nextTurn = [1, 2, 3, 0] as const
const oppositeTurn = [2, 3, 0, 1] as const

export const createPlan = (): Plan => ({ previews: new Map(), touches: new Map(), draftOpensAt: 0, earlyPicks: 0 })

export const pauseDraft = (plan: Plan, now: number): Plan => ({ ...plan, draftOpensAt: now + draftPauseMs })

export const cancelTouches = (plan: Plan): Plan => ({ ...plan, touches: new Map() })

export function dragOf(plan: Plan, seat: Seat): Drag | undefined {
  for (const held of plan.touches.values()) {
    if (held.kind === 'drag' && held.seat === seat) return held
  }
}

export function moveOf(plan: Plan, seat: Seat): Move {
  const drag = dragOf(plan, seat)
  return {
    placement: drag ? placementOf(drag) : plan.previews.get(seat)?.placement,
    claim: plan.claim?.seat === seat ? plan.claim.slot : undefined,
  }
}

/** The active seat picks from the row only after its own tile fits, or fits nowhere. */
export function canPick(plan: Plan, { tile, island, seat }: NonNullable<Table['active']>) {
  if (!tile || legalPlacements(island, tile).length === 0) return true
  const { placement } = moveOf(plan, seat)
  return placement !== undefined && !dragOf(plan, seat) && isLegal(island, tile, placement)
}

/** What the active seat would commit now. Without a placement it is a discard. */
export function readyMove(plan: Plan, { active, openSlots }: Pick<Table, 'active' | 'openSlots'>): Move | undefined {
  if (!active || dragOf(plan, active.seat)) return
  const { placement, claim } = moveOf(plan, active.seat)
  if (openSlots.length > 0 && claim === undefined) return
  const { tile, island } = active
  if (!tile || legalPlacements(island, tile).length === 0) return { placement: undefined, claim }
  return placement && isLegal(island, tile, placement) ? { placement, claim } : undefined
}

/**
 * A move that needs no button: it takes effect after a short time to change it.
 * A last-round placement is not one, because nothing after it could put it right.
 */
export function settlingMove(plan: Plan, table: Pick<Table, 'active' | 'openSlots'>): Move | undefined {
  if (table.active && isTileHeld(plan, table.active.seat)) return
  const move = readyMove(plan, table)
  return move?.placement && move.claim === undefined ? undefined : move
}

export const claimSlot = (plan: Plan, seat: Seat, slot: number): Plan => ({ ...plan, claim: { seat, slot } })

export function commit(plan: Plan, table: Pick<Table, 'active' | 'openSlots' | 'now'>): ReturnType<typeof touch> {
  const move = readyMove(plan, table)
  if (!move || !table.active) return { plan }
  const { seat } = table.active
  return { plan: afterCommit(plan, seat, table.now), commit: { seat, move } }
}

export function touch(plan: Plan, contact: Contact, table: Table): { readonly plan: Plan; readonly commit?: Commit } {
  switch (contact.phase) {
    case 'down': return { plan: press(plan, contact, table) }
    case 'move': return { plan: slide(plan, contact, table) }
    case 'up': return lift(slide(plan, contact, table), contact.id, table)
    case 'cancel': return { plan: withoutTouch(plan, contact.id) }
  }
}

function placeAround(cell: Cell, held: SquareIndex, turn: Turn): Placement {
  const at = held === 0 ? cell : cellsOf({ at: cell, turn: oppositeTurn[turn] })[1]
  return { at, turn }
}

const placementOf = ({ cell, held, turn }: Drag) => cell && placeAround(cell, held, turn)

const withTouch = (plan: Plan, id: number, held: Press | Drag): Plan =>
  ({ ...plan, touches: new Map(plan.touches).set(id, held) })

function withoutTouch(plan: Plan, id: number): Plan {
  const touches = new Map(plan.touches)
  touches.delete(id)
  return { ...plan, touches }
}

function withPreview(plan: Plan, seat: Seat, preview: Preview | undefined): Plan {
  const previews = new Map(plan.previews)
  if (preview) previews.set(seat, preview)
  else previews.delete(seat)
  return { ...plan, previews }
}

const seatOf = (held: Press | Drag) =>
  held.kind === 'drag' ? held.seat : held.target.kind === 'slot' ? undefined : held.target.seat

/** Whether a finger is on the seat's tile, before or during a drag. */
export const isTileHeld = (plan: Plan, seat: Seat) =>
  [...plan.touches.values()].some(held =>
    seatOf(held) === seat && (held.kind === 'drag' || held.target.kind === 'tile'))

function press(plan: Plan, { id, x, y }: Contact, { targetAt, now }: Table): Plan {
  const target = targetAt(x, y)
  if (!target) return plan
  if (target.kind === 'tile' && isTileHeld(plan, target.seat)) return plan
  if (target.kind === 'slot' && now < plan.draftOpensAt) return plan
  return withTouch(plan, id, { kind: 'press', target, x, y })
}

function slide(plan: Plan, { id, x, y }: Contact, { cellAt }: Table): Plan {
  const held = plan.touches.get(id)
  if (!held) return plan
  if (held.kind === 'drag') return withTouch(plan, id, dragTo(held, x, y, cellAt))
  if (Math.hypot(x - held.x, y - held.y) < dragThreshold) return plan
  if (held.target.kind !== 'tile') return withoutTouch(plan, id)
  const { seat, square } = held.target
  return withTouch(plan, id, dragTo({
    kind: 'drag',
    seat,
    held: square,
    turn: plan.previews.get(seat)?.placement.turn ?? 0,
    offsetY: held.y < tableMiddleY ? fingerOffset : -fingerOffset,
  }, x, y, cellAt))
}

function dragTo(drag: Omit<Drag, 'x' | 'y' | 'cell'>, fingerX: number, fingerY: number, cellAt: Table['cellAt']): Drag {
  const y = fingerY + drag.offsetY
  return { ...drag, x: fingerX, y, cell: cellAt(drag.seat, fingerX, y) }
}

function lift(plan: Plan, id: number, table: Table): ReturnType<typeof touch> {
  const held = plan.touches.get(id)
  if (!held) return { plan }
  const lifted = withoutTouch(plan, id)
  if (held.kind === 'press') return tap(lifted, held.target, table)
  const placement = placementOf(held)
  return { plan: withPreview(lifted, held.seat, placement && { placement, held: held.held }) }
}

function tap(plan: Plan, target: Target, table: Table): ReturnType<typeof touch> {
  switch (target.kind) {
    case 'tile':
    case 'rotate': return { plan: rotate(plan, target.seat) }
    case 'slot': {
      const { active, openSlots } = table
      if (!active || !openSlots.includes(target.slot)) return { plan }
      if (!canPick(plan, active) || !table.canFingerPick) return { plan: { ...plan, earlyPicks: plan.earlyPicks + 1 } }
      return { plan: claimSlot(plan, active.seat, target.slot) }
    }
    case 'done': return target.seat === table.active?.seat ? commit(plan, table) : { plan }
  }
}

function rotate(plan: Plan, seat: Seat): Plan {
  for (const [id, held] of plan.touches) {
    if (held.kind === 'drag' && held.seat === seat) return withTouch(plan, id, { ...held, turn: nextTurn[held.turn] })
  }
  const preview = plan.previews.get(seat)
  if (!preview) return plan
  const { placement, held } = preview
  const pivot = cellsOf(placement)[held]
  return withPreview(plan, seat, { held, placement: placeAround(pivot, held, nextTurn[placement.turn]) })
}

/** Touches that began before the commit were aimed at the old turn, so they must not act on the next one. */
function afterCommit(plan: Plan, seat: Seat, now: number): Plan {
  const touches = new Map([...plan.touches].filter(([, held]) => {
    const owner = seatOf(held)
    return owner !== undefined && owner !== seat
  }))
  return pauseDraft({ ...withPreview(plan, seat, undefined), touches, claim: undefined }, now)
}
