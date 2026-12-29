import type { Point } from './layout.ts'
import type { Seat } from './types.ts'

/** A physical Piece on the table. `glyph` is the number that Board reads from its base. */
export type Piece = Point & { readonly glyph: number }

export type Sighting = Point & {
  readonly isHere: boolean
  /** When Board last saw it. */
  readonly at: number
  /** It has stayed within `wobble` of this spot since `since`. */
  readonly anchor: Point
  readonly since: number
  /** Where it stood when a turn to pick began. It picks nothing there until it is moved or lifted. */
  readonly parked?: Point
  /** Not seen for so long that its player may pick with a finger. */
  readonly isMissing: boolean
}
export type Aim = { readonly slot: number; readonly since: number }

export type Pieces = {
  readonly owners: ReadonlyMap<Seat, number>
  readonly seen: ReadonlyMap<number, Sighting>
  /** The open tile that the active seat's Piece is on. */
  readonly aim?: Aim
  /** Names the pick that is open now, to notice when the next one opens. */
  readonly pick?: string
}

/** Pixels. Board has about 3.6 to a millimeter. */
const wobble = 24
const parkedReach = 40
/** Milliseconds. A shorter gap is a sensor flicker, not a lift. */
const flicker = 200
const liftedAfter = 1000
const missingAfter = 3000
export const restMs = 600
export const aimMs = 800

export const createPieces = (): Pieces => ({ owners: new Map(), seen: new Map() })

export const ownerOf = ({ owners }: Pieces, glyph: number) =>
  [...owners].find(([, owned]) => owned === glyph)?.[0]

export function pieceOf({ owners, seen }: Pieces, seat: Seat): Sighting | undefined {
  const glyph = owners.get(seat)
  return glyph === undefined ? undefined : seen.get(glyph)
}

const distance = (a: Point, b: Point) => Math.hypot(a.x - b.x, a.y - b.y)

export const isResting = ({ isHere, since }: Sighting, now: number) => isHere && now - since >= restMs

function follow(before: Sighting | undefined, { x, y }: Point, now: number): Sighting {
  const isSame = before && (before.isHere || now - before.at <= flicker)
  const isStill = isSame && distance(before.anchor, { x, y }) <= wobble
  const parked = before?.parked
  const isParked = parked && (before.isHere || now - before.at < liftedAfter) && distance(parked, { x, y }) <= parkedReach
  return {
    x, y, isHere: true, at: now, isMissing: false,
    anchor: isStill ? before.anchor : { x, y },
    since: isStill ? before.since : now,
    parked: isParked ? parked : undefined,
  }
}

/** Takes in every Piece that Board sees now. Of two with the same glyph, the one nearer to the last spot counts. */
export function look(pieces: Pieces, found: readonly Piece[], now: number): Pieces {
  if (found.length === 0 && pieces.seen.size === 0) return pieces
  const seen = new Map<number, Sighting>()
  for (const [glyph, sighting] of pieces.seen) {
    seen.set(glyph, { ...sighting, isHere: false, at: sighting.isHere ? now : sighting.at })
  }
  for (const piece of found) {
    const before = pieces.seen.get(piece.glyph)
    const taken = seen.get(piece.glyph)
    if (taken?.isHere && before && distance(before, taken) <= distance(before, piece)) continue
    seen.set(piece.glyph, follow(before, piece, now))
  }
  return { ...pieces, seen }
}

export function markMissing(pieces: Pieces, now: number): Pieces {
  const late = [...pieces.seen].filter(([, { isHere, isMissing, at }]) => !isHere && !isMissing && now - at >= missingAfter)
  if (late.length === 0) return pieces
  return { ...pieces, seen: new Map([...pieces.seen, ...late.map(([glyph, sighting]) => [glyph, { ...sighting, isMissing: true }] as const)]) }
}

/** After a pause Board counts its contacts anew. A Piece that still stands there was left, not put down. */
export function forgetContacts(pieces: Pieces, now: number): Pieces {
  const seen = [...pieces.seen].map(([glyph, sighting]) =>
    [glyph, { ...sighting, isHere: false, at: now, parked: sighting.parked ?? { x: sighting.x, y: sighting.y } }] as const)
  return { ...pieces, seen: new Map(seen), aim: undefined }
}

/** The free Piece that has come to rest in a seat which has none, or whose own Piece is missing. */
export function newcomer(
  pieces: Pieces, seat: Seat, { isAt, isWelcome }: { isAt: (point: Point) => boolean; isWelcome: (glyph: number) => boolean }, now: number,
): number | undefined {
  const own = pieceOf(pieces, seat)
  if (own && !own.isMissing) return undefined
  return [...pieces.seen].find(([glyph, sighting]) =>
    isResting(sighting, now) && isAt(sighting) && isWelcome(glyph) && ownerOf(pieces, glyph) === undefined)?.[0]
}

export const give = (pieces: Pieces, seat: Seat, glyph: number): Pieces =>
  ({ ...pieces, owners: new Map(pieces.owners).set(seat, glyph) })

export function release(pieces: Pieces, seat: Seat): Pieces {
  const owners = new Map(pieces.owners)
  owners.delete(seat)
  return { ...pieces, owners }
}

/** Opens a pick once. A Piece that already stands on the row then has to be moved or lifted first. */
export function openPick(pieces: Pieces, pick: string | undefined, seat: Seat | undefined, isOnRow: (point: Point) => boolean): Pieces {
  if (pick === pieces.pick) return pieces
  const glyph = seat === undefined ? undefined : pieces.owners.get(seat)
  const sighting = glyph === undefined ? undefined : pieces.seen.get(glyph)
  const opened = { ...pieces, pick, aim: undefined }
  if (pick === undefined || glyph === undefined || !sighting || !isOnRow(sighting)) return opened
  return { ...opened, seen: new Map(pieces.seen).set(glyph, { ...sighting, parked: { x: sighting.x, y: sighting.y } }) }
}

/** `slotAt` names an open tile. A lost Piece keeps its aim for a flicker, but picks only while Board sees it. */
export function aimWith(pieces: Pieces, seat: Seat, slotAt: (point: Point) => number | undefined, now: number): Pieces {
  const sighting = pieceOf(pieces, seat)
  const isNear = sighting && !sighting.parked && (sighting.isHere || now - sighting.at <= flicker)
  const slot = isNear ? slotAt(sighting) : undefined
  if (!sighting || slot === undefined) return pieces.aim ? { ...pieces, aim: undefined } : pieces
  const since = pieces.aim?.slot === slot ? Math.max(pieces.aim.since, sighting.since) : now
  return since === pieces.aim?.since && slot === pieces.aim.slot ? pieces : { ...pieces, aim: { slot, since } }
}

/** The tile that the active seat's Piece has stood on for long enough. */
export function pickedSlot(pieces: Pieces, seat: Seat, now: number): number | undefined {
  const { aim } = pieces
  return aim && pieceOf(pieces, seat)?.isHere && now - aim.since >= aimMs ? aim.slot : undefined
}

/** When something changes although no contact does. */
export const deadlines = ({ seen, aim }: Pieces): readonly number[] => [
  ...(aim ? [aim.since + aimMs] : []),
  ...[...seen.values()].flatMap(({ isHere, isMissing, since, at }) =>
    isHere ? [since + restMs] : isMissing ? [] : [at + flicker + 1, at + missingAfter]),
]
