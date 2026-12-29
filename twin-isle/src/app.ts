import type { Contact } from './contacts.ts'
import { dealGame } from './deal.ts'
import { contains, controls, homes, quarters, rowArea, seatAreas, seats, sides, slotUnder, type Point, type Rect, type Side } from './layout.ts'
import { act, turnOf } from './match.ts'
import {
  aimWith, createPieces, deadlines, forgetContacts, give, isResting, look, markMissing, newcomer, openPick, ownerOf, pickedSlot, pieceOf, release,
  type Piece, type Pieces,
} from './pieces.ts'
import { canPick, cancelTouches, claimSlot, commit, createPlan, pauseDraft, settlingMove, touch, type Commit, type Move, type Plan } from './plan.ts'
import { canStart, chooseSize, newSetup, toggleBonus, toggleSeat, type Bonuses, type Setup } from './setup.ts'
import { claimColumn, tableOf, turnState } from './table.ts'
import type { Match, Seat } from './types.ts'

type Command =
  | { readonly kind: 'seat'; readonly seat: Seat }
  | { readonly kind: 'size'; readonly size: Setup['size'] }
  | { readonly kind: 'bonus'; readonly bonus: keyof Bonuses }
  | { readonly kind: 'pickWith'; readonly pickWith: Setup['pickWith'] }
  | { readonly kind: 'deal' | 'setup' | 'keep' | 'sound' }
  | { readonly kind: 'ask'; readonly side: Side }
type Button = { readonly area: Rect; readonly command: Command }

/** A finished move that takes effect at `endsAt`, unless its player changes it. */
export type Settling = { readonly key: string; readonly endsAt: number; readonly length: number }

/** A Piece that stands in the way. Its player has to lift it, and then keep it (`back`) or put it on a tile (`again`). */
export type Stray = Point & { readonly seat?: Seat; readonly advice: 'back' | 'again' }

export type App = {
  readonly setup: Setup
  /** Absent on the start screen. */
  readonly match?: Match
  readonly plan: Plan
  /** The active seat also took the turn before this one. */
  readonly isAgain: boolean
  /** The side of the table that the open "Start a new game?" question faces. */
  readonly asking?: Side
  readonly isMuted: boolean
  readonly settling?: Settling
  /** Empty while players pick with their fingers. */
  readonly pieces: Pieces
  readonly strays: readonly Stray[]
  readonly buttonTouches: ReadonlyMap<number, Button>
  readonly buttonsOpenAt: number
}

const buttonPauseMs = 300
const pickMs = 2000
const discardMs = 4000
/** Pixels. The hand that holds a Piece also touches Board, up to about 3 cm from it. */
const handReach = 110

export function createApp(match?: Match, plan: Plan = createPlan()): App {
  const setup = match
    ? { ...newSetup, seats: match.players.map(({ seat }) => seat), size: match.players[0]?.island.size ?? 5 }
    : newSetup
  return { setup, match, plan, isAgain: false, isMuted: false, pieces: createPieces(), strays: [], buttonTouches: new Map(), buttonsOpenAt: 0 }
}

/** Also gives a finished move its whole time again. */
export const cancelAll = (app: App, now: number): App =>
  settled({ ...app, plan: cancelTouches(app.plan), buttonTouches: new Map(), settling: undefined, pieces: forgetContacts(app.pieces, now) }, now)

function settled(app: App, now: number): App {
  const { match, plan, asking, settling, pieces: { aim } } = app
  const isChanging = aim !== undefined && aim.slot !== plan.claim?.slot
  const move = match && !asking && !isChanging && settlingMove(plan, turnState(match))
  if (!move) return settling ? { ...app, settling: undefined } : app
  const key = JSON.stringify([match.phase, match.deck.length, move])
  if (key === settling?.key) return app
  const length = move.claim === undefined ? discardMs : pickMs
  return { ...app, settling: { key, endsAt: now + length, length } }
}

/** Does what only waiting brings: a Piece comes to rest, or the time to change a finished move is over. */
export function advance(before: App, now: number): App {
  const app = settled(watch(before, now), now)
  const { match, plan, settling } = app
  if (!match || !settling || now < settling.endsAt) return app
  return settled(watch(finish(app, match, commit(plan, { ...turnState(match), now }), now), now), now)
}

/** When to call `advance` next, even if no contact comes. */
export function nextAlarm({ settling, pieces }: App, now: number): number | undefined {
  const times = [...(settling ? [settling.endsAt] : []), ...deadlines(pieces)].filter(time => time > now)
  return times.length > 0 ? Math.min(...times) : undefined
}

export const see = (app: App, found: readonly Piece[], now: number): App =>
  app.setup.pickWith === 'pieces' ? { ...app, pieces: look(app.pieces, found, now) } : app

function watch(app: App, now: number): App {
  if (app.setup.pickWith !== 'pieces') return app
  const picked = pickWithPiece(takePieces({ ...app, pieces: markMissing(app.pieces, now) }, now), now)
  return { ...picked, strays: straysOf(picked, now) }
}

function takePieces(app: App, now: number): App {
  const candidates = app.match ? app.match.players.map(({ seat }) => seat) : seats
  return candidates.reduce((app, seat) => {
    const area = (app.match ? homes : quarters)[seat]!
    const glyph = newcomer(app.pieces, seat, point => contains(area, point), now)
    if (glyph === undefined) return app
    const setup = app.match || app.setup.seats.includes(seat) ? app.setup : toggleSeat(app.setup, seat)
    return { ...app, setup, pieces: give(app.pieces, seat, glyph) }
  }, app)
}

function pickWithPiece(app: App, now: number): App {
  const { match, plan, asking } = app
  const { active, openSlots } = match && !asking ? turnState(match) : { openSlots: [] }
  const isOpen = match && active && openSlots.length > 0 && canPick(plan, active)
  const pick = isOpen ? JSON.stringify([match.phase, match.deck.length]) : undefined
  const opened = openPick(app.pieces, pick, active?.seat, point => contains(rowArea, point))
  if (!isOpen) return { ...app, pieces: opened }
  const openSlotAt = (point: Point) => {
    const slot = slotUnder(claimColumn(match), point)
    return slot !== undefined && openSlots.includes(slot) ? slot : undefined
  }
  const pieces = aimWith(opened, active.seat, openSlotAt, now)
  const slot = pickedSlot(pieces, active.seat, now)
  return { ...app, pieces, plan: slot === undefined || slot === plan.claim?.slot ? plan : claimSlot(plan, active.seat, slot) }
}

function straysOf({ match, pieces }: App, now: number): readonly Stray[] {
  if (!match || match.phase.kind === 'over') return []
  const picker = pieces.pick === undefined ? undefined : turnOf(match)?.seat
  return [...pieces.seen].flatMap(([glyph, sighting]): readonly Stray[] => {
    const { x, y, parked } = sighting
    const isOnRow = contains(rowArea, sighting)
    if (homes.some(home => contains(home, sighting))) return []
    if (!isResting(sighting, now) || !isOnRow && !match.players.some(({ seat }) => contains(seatAreas[seat].island, sighting))) return []
    const seat = ownerOf(pieces, glyph)
    if (seat === undefined || seat !== picker) return [{ seat, x, y, advice: 'back' }]
    return parked && isOnRow ? [{ seat, x, y, advice: 'again' }] : []
  })
}

/** Whether the active seat has a Piece to pick with, or has to pick with a finger. */
export function hasPieceToPick({ match, pieces }: Pick<App, 'match' | 'pieces'>): boolean {
  const seat = match && turnOf(match)?.seat
  const sighting = seat === undefined ? undefined : pieceOf(pieces, seat)
  return sighting !== undefined && !sighting.isMissing
}

const isHandOnRow = ({ match, pieces: { seen } }: App, point: Point) =>
  match !== undefined && contains(rowArea, point) &&
  [...seen.values()].some(({ isHere, x, y }) => isHere && Math.hypot(x - point.x, y - point.y) <= handReach)

export const receive = (app: App, contact: Contact, clock: Clock): App => settled(respond(app, contact, clock), clock.now)

export type Clock = { readonly now: number; readonly random: () => number }

function respond(app: App, contact: Contact, { now, random }: Clock): App {
  if (contact.phase === 'up' && isHandOnRow(app, contact)) return respond(app, { ...contact, phase: 'cancel' }, { now, random })
  const pressed = app.buttonTouches.get(contact.id)
  if (pressed) {
    if (contact.phase === 'move') return app
    const buttonTouches = new Map(app.buttonTouches)
    buttonTouches.delete(contact.id)
    const lifted = { ...app, buttonTouches }
    return contact.phase === 'up' && contains(pressed.area, contact) ? run(lifted, pressed.command, now, random) : lifted
  }
  if (contact.phase === 'down') {
    if (isHandOnRow(app, contact)) return app
    const button = buttonsOf(app).find(({ area }) => contains(area, contact))
    if (button) {
      return now < app.buttonsOpenAt ? app
        : { ...app, buttonTouches: new Map(app.buttonTouches).set(contact.id, button) }
    }
    if (app.asking && contains(controls.question[app.asking], contact)) return app
  }
  if (!app.match) return app
  return finish(app, app.match, touch(app.plan, contact, tableOf(app.match, app.plan, { now, canFingerPick: !hasPieceToPick(app) })), now)
}

function finish(app: App, before: Match, { plan, commit }: { readonly plan: Plan; readonly commit?: Commit }, now: number): App {
  if (!commit) return { ...app, plan }
  const match = commitMove(before, commit.move)
  return match.phase.kind === 'over' ? changeScreen(app, now, { match, plan }) : { ...app, plan, match, isAgain: turnOf(match)?.seat === commit.seat }
}

const changeScreen = (app: App, now: number, { match, plan }: Pick<App, 'match' | 'plan'>): App => ({
  ...app, match, plan: pauseDraft(plan, now), isAgain: false, asking: undefined, buttonTouches: new Map(), buttonsOpenAt: now + buttonPauseMs,
})

function buttonsOf({ match, asking }: App): readonly Button[] {
  const onBothSides = (area: Readonly<Record<Side, Rect>>, command: Command) =>
    sides.map((side): Button => ({ area: area[side], command }))
  const sound = onBothSides(controls.sound, { kind: 'sound' })
  if (!match) {
    return [
      ...sound,
      ...seats.map((seat): Button => ({ area: seatAreas[seat].island, command: { kind: 'seat', seat } })),
      ...onBothSides(controls.fingers, { kind: 'pickWith', pickWith: 'fingers' }),
      ...onBothSides(controls.pieces, { kind: 'pickWith', pickWith: 'pieces' }),
      ...onBothSides(controls.five, { kind: 'size', size: 5 }),
      ...onBothSides(controls.seven, { kind: 'size', size: 7 }),
      ...onBothSides(controls.centered, { kind: 'bonus', bonus: 'centered' }),
      ...onBothSides(controls.complete, { kind: 'bonus', bonus: 'complete' }),
      ...onBothSides(controls.start, { kind: 'deal' }),
    ]
  }
  if (match.phase.kind === 'over') {
    return [...sound, ...onBothSides(controls.again, { kind: 'deal' }), ...onBothSides(controls.change, { kind: 'setup' })]
  }
  return [
    ...sound,
    ...sides.map((side): Button => ({ area: controls.newGame[side], command: { kind: 'ask', side } })),
    ...(asking ? [
      { area: controls.keep[asking], command: { kind: 'keep' } },
      { area: controls.end[asking], command: { kind: 'setup' } },
    ] as const : []),
  ]
}

function run(app: App, command: Command, now: number, random: () => number): App {
  switch (command.kind) {
    case 'seat': {
      const { seat } = command
      if (wasPieceIn(app, quarters[seat]!, now)) return app
      return { ...app, setup: toggleSeat(app.setup, seat), pieces: release(app.pieces, seat) }
    }
    case 'pickWith': return { ...app, setup: { ...app.setup, pickWith: command.pickWith }, pieces: createPieces() }
    case 'size': return { ...app, setup: chooseSize(app.setup, command.size) }
    case 'bonus': return { ...app, setup: toggleBonus(app.setup, command.bonus) }
    case 'sound': return { ...app, isMuted: !app.isMuted }
    case 'ask': return { ...app, plan: pauseDraft(app.plan, now), asking: command.side }
    case 'keep': return { ...app, plan: pauseDraft(app.plan, now), asking: undefined }
    case 'setup': return changeScreen(app, now, { plan: createPlan() })
    case 'deal': return canStart(app.setup)
      ? changeScreen(app, now, { match: dealGame(app.setup, random), plan: createPlan() }) : app
  }
}

/** The hand that brings or takes a Piece must not also tap its corner. */
const wasPieceIn = ({ pieces: { seen } }: App, area: Rect, now: number) =>
  [...seen.values()].some(piece => contains(area, piece) && (piece.isHere || now - piece.at < 1000))

function commitMove(match: Match, { placement, claim }: Move): Match {
  if (match.phase.kind !== 'opening') return act(match, { kind: 'turn', placement, claim })
  if (claim === undefined) throw new Error('An opening move must claim a tile')
  return act(match, { kind: 'claim', slot: claim })
}
