import { arcadeColors, colorSeats, type GlyphColors, type PieceColor } from './colors.ts'
import type { Contact } from './contacts.ts'
import { dealGame } from './deal.ts'
import { contains, controls, homes, quarters, rowArea, seatAreas, seats, sides, slotUnder, type Point, type Rect, type Side } from './layout.ts'
import { act, turnOf } from './match.ts'
import {
  aimWith, beginTurn, createPieces, deadlines, flicker, forgetContacts, give, isResting, look, markMissing, newcomer, pickedSlot, pieceOf, release, withoutAim,
  type Piece, type Pieces, type Sighting,
} from './pieces.ts'
import { canPick, cancelTouches, claimSlot, commit, createPlan, pauseDraft, settlingMove, touch, type Commit, type Move, type Plan } from './plan.ts'
import { canStart, chooseSize, newSetup, seatPlayers, toggleBonus, toggleSeat, type Bonuses, type Setup } from './setup.ts'
import { claimColumn, claimedTiles, slotAreas, tableOf, turnState } from './table.ts'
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

/** `again`: the active player's Piece stood here before the turn, so it has to be lifted once. `stranger`: a Piece on the row that nobody plays with. */
type Obstacle = Point & { readonly seat?: Seat; readonly advice: 'again' | 'stranger' }
/** A picked tile whose Piece was lifted or stands elsewhere. */
type Gap = Point & { readonly seat: Seat; readonly advice: 'gap' }
/** A Piece that this seat cannot have, because another player has its color (`taken`) or the game does not know it. */
export type Refused = Point & { readonly seat: Seat; readonly advice: 'taken' | 'unknown'; readonly color?: PieceColor }
export type Stray = Obstacle | Gap | Refused
export const isRefused = (stray: Stray): stray is Refused => stray.advice === 'taken' || stray.advice === 'unknown'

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
  readonly glyphColors: GlyphColors
  /** The color and name of each player. Empty while players pick with their fingers: then each seat has its own. */
  readonly colors: ReadonlyMap<Seat, PieceColor>
  readonly buttonTouches: ReadonlyMap<number, Button>
  readonly buttonsOpenAt: number
}

const buttonPauseMs = 300
const pickMs = 2000
const discardMs = 4000
/** Pixels. The hand that holds a Piece also touches Board, up to about 3 cm from it. */
const handReach = 110

export function createApp(match?: Match, plan: Plan = createPlan(), glyphColors: GlyphColors = arcadeColors): App {
  const setup = match
    ? { ...newSetup, seats: match.players.map(({ seat }) => seat), size: match.players[0]?.island.size ?? 5 }
    : newSetup
  return {
    setup, match, plan, glyphColors, isAgain: false, isMuted: false, pieces: createPieces(), strays: [], colors: new Map(), buttonTouches: new Map(), buttonsOpenAt: 0,
  }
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
  const seen = { ...app, pieces: markMissing(app.pieces, now) }
  const picked = pickWithPiece(withColors(seen.match ? replacePieces(seen, seen.match, now) : seatPieces(seen, now)), now)
  return { ...picked, strays: [...straysOf(picked, now), ...refusedPieces(picked, now)] }
}

function withColors(app: App): App {
  const playing = app.match?.players.map(({ seat }) => seat) ?? app.setup.seats
  const colorOfPiece = (seat: Seat) => app.glyphColors.get(app.pieces.owners.get(seat) ?? 0)
  return { ...app, colors: colorSeats(playing, colorOfPiece, app.colors) }
}

/** Whether another seat has a different Piece of the same color. */
const isColorTaken = ({ glyphColors }: App, owners: Pieces['owners'], seat: Seat, glyph: number) =>
  [...owners].some(([other, owned]) => other !== seat && owned !== glyph && glyphColors.get(owned) === glyphColors.get(glyph))

/** On the start screen a Piece takes its player along: put in another corner, it moves them there. */
function seatPieces(app: App, now: number): App {
  const { seen } = app.pieces
  const owners = new Map(app.pieces.owners)
  const restsIn = (seat: Seat, glyph: number) => {
    const sighting = seen.get(glyph)
    return sighting !== undefined && isResting(sighting, now) && contains(quarters[seat]!, sighting)
  }
  const needsPiece = (seat: Seat) => {
    const own = owners.get(seat)
    return own === undefined || seen.get(own)?.isMissing || seats.some(other => other !== seat && restsIn(other, own))
  }
  const left = new Set<Seat>()
  for (const seat of seats.filter(needsPiece)) {
    const glyph = [...seen.keys()].find(glyph => restsIn(seat, glyph) && app.glyphColors.has(glyph) && !isColorTaken(app, owners, seat, glyph))
    if (glyph === undefined) continue
    const before = [...owners].find(([, owned]) => owned === glyph)?.[0]
    if (before !== undefined) {
      owners.delete(before)
      left.add(before)
    }
    owners.set(seat, glyph)
    left.delete(seat)
  }
  if ([...owners].every(([seat, glyph]) => app.pieces.owners.get(seat) === glyph)) return app
  const taken = seats.filter(seat => owners.has(seat) || app.setup.seats.includes(seat) && !left.has(seat))
  return { ...app, setup: seatPlayers(app.setup, taken), pieces: { ...app.pieces, owners } }
}

/** During a match only a player whose own Piece is away takes a new one, in a color that nobody has. */
function replacePieces(app: App, match: Match, now: number): App {
  return match.players.reduce((app, { seat }) => {
    if (hasPiece(app, seat)) return app
    const glyph = newcomer(app.pieces, {
      isAt: point => contains(homes[seat]!, point),
      isWelcome: glyph => refusalOf(app, seat, glyph) === undefined,
    }, now)
    return glyph === undefined ? app : withColors({ ...app, pieces: give(app.pieces, seat, glyph) })
  }, app)
}

function refusalOf(app: App, seat: Seat, glyph: number): Pick<Refused, 'advice' | 'color'> | undefined {
  const color = app.glyphColors.get(glyph)
  if (!color) return { advice: 'unknown' }
  const isTaken = app.match
    ? [...app.colors].some(([other, taken]) => other !== seat && taken === color)
    : isColorTaken(app, app.pieces.owners, seat, glyph)
  return isTaken ? { advice: 'taken', color } : undefined
}

function refusedPieces(app: App, now: number): readonly Refused[] {
  const { match, pieces } = app
  if (match?.phase.kind === 'over') return []
  const playing = match?.players.map(({ seat }) => seat) ?? seats
  return playing.flatMap(seat => {
    const area = (match ? homes : quarters)[seat]!
    const isInside = (sighting: Point & { readonly isHere: boolean } | undefined) => sighting?.isHere && contains(area, sighting)
    if (isInside(pieceOf(pieces, seat))) return []
    const refused = [...pieces.seen].flatMap(([glyph, sighting]) => {
      const refusal = isInside(sighting) && isResting(sighting, now) ? refusalOf(app, seat, glyph) : undefined
      return refusal ? [{ seat, x: sighting.x, y: sighting.y, ...refusal }] : []
    })
    return refused.slice(0, 1)
  })
}

type Table = Partial<Pick<App, 'pieces' | 'glyphColors' | 'colors'>>

/** During a match both Pieces of a color belong to the player of that color, and either can do the next move. */
export function piecesOf({ pieces, glyphColors, colors }: Table, seat: Seat): readonly (readonly [glyph: number, sighting: Sighting])[] {
  const color = colors?.get(seat)
  return color && pieces ? [...pieces.seen].filter(([glyph]) => glyphColors?.get(glyph) === color) : []
}

/** Whether the seat has a Piece to pick with, or has to pick with a finger. */
export const hasPiece = (table: Table, seat: Seat) => piecesOf(table, seat).some(([, { isMissing }]) => !isMissing)

const openSlotUnder = (match: Match, openSlots: readonly number[]) => (point: Point) => {
  const slot = slotUnder(slotAreas(match, claimColumn(match)), point)
  return slot !== undefined && openSlots.includes(slot) ? slot : undefined
}

function pickWithPiece(app: App, now: number): App {
  const { match, plan, asking } = app
  if (!match) return { ...app, pieces: beginTurn(app.pieces, undefined, [], () => false) }
  const { active, openSlots } = turnState(match)
  const glyphs = active ? piecesOf(app, active.seat).map(([glyph]) => glyph) : []
  const begun = beginTurn(app.pieces, JSON.stringify([match.phase, match.deck.length]), glyphs, point => contains(rowArea, point))
  if (!active || asking || openSlots.length === 0 || !canPick(plan, active)) return { ...app, pieces: withoutAim(begun) }
  const pieces = aimWith(begun, glyphs, openSlotUnder(match, openSlots), now)
  const slot = pickedSlot(pieces, now)
  return { ...app, pieces, plan: slot === undefined || slot === plan.claim?.slot ? plan : claimSlot(plan, active.seat, slot) }
}

const middleOf = ({ x, y, width, height }: Rect): Point => ({ x: x + width / 2, y: y + height / 2 })

function straysOf(app: App, now: number): readonly Stray[] {
  const { match, plan, pieces, colors, glyphColors } = app
  if (!match || match.phase.kind === 'over') return []
  const { active, openSlots } = turnState(match)
  const isLastRound = match.phase.kind === 'playing' && openSlots.length === 0
  if (isLastRound) return []
  const strangers = [...pieces.seen].flatMap(([glyph, sighting]): readonly Stray[] => {
    const isPlaying = [...colors.values()].some(color => color === glyphColors.get(glyph))
    return !isPlaying && isResting(sighting, now) && contains(rowArea, sighting) ? [{ x: sighting.x, y: sighting.y, advice: 'stranger' }] : []
  })
  const openSlotAt = openSlotUnder(match, openSlots)
  const early = active && canPick(plan, active)
    ? piecesOf(app, active.seat).filter(([, sighting]) => sighting.parked && isResting(sighting, now) && openSlotAt(sighting) !== undefined) : []
  return [
    ...strangers,
    ...early.map(([, { x, y }]): Stray => ({ seat: active!.seat, x, y, advice: 'again' })),
    ...match.players.flatMap(({ seat }) => seat === active?.seat ? [] : gapsOf(app, match, seat, now)),
  ]
}

/** The picked tiles of a seat that wait for a Piece which is on the table, but not on any tile of its player. */
function gapsOf(app: App, match: Match, seat: Seat, now: number): readonly Stray[] {
  const spots = claimedTiles(match, seat).map(({ area }) => area)
  const standsOn = (spot: Rect) => (sighting: Point) => slotUnder([spot], sighting) !== undefined
  const known = piecesOf(app, seat).map(([, sighting]) => sighting).filter(({ isMissing }) => !isMissing)
  const isAway = known.some(sighting => sighting.isHere
    ? isResting(sighting, now) && !contains(homes[seat]!, sighting) && !spots.some(spot => standsOn(spot)(sighting))
    : now - sighting.at > flicker)
  if (!isAway) return []
  return spots.filter(spot => !known.some(sighting => sighting.isHere && standsOn(spot)(sighting)))
    .map(spot => ({ seat, ...middleOf(spot), advice: 'gap' }))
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
  return finish(app, app.match, touch(app.plan, contact, tableOf(app.match, app.plan, { now, canFingerPick: !hasPiece(app, turnOf(app.match)?.seat ?? 0) })), now)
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
  const isPlaying = match !== undefined && match.phase.kind !== 'over'
  const sound = onBothSides(isPlaying ? controls.soundInPlay : controls.sound, { kind: 'sound' })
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
  if (!isPlaying) {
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
    case 'pickWith': return { ...app, setup: { ...app.setup, pickWith: command.pickWith }, pieces: createPieces(), strays: [], colors: new Map() }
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
