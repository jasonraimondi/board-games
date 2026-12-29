import { bounds, cellsOf, keyOf } from './island.ts'
import type { Cell, Island, Placement, Seat, Turn } from './types.ts'

export type Point = { readonly x: number; readonly y: number }
export type Rect = Point & { readonly width: number; readonly height: number }
export type SeatAreas = Readonly<Record<'tray' | 'island' | 'name' | 'well' | 'rotate' | 'badge', Rect>>
export type Side = 'north' | 'south'
export type IslandFrame = {
  readonly seat: Seat
  readonly size: Island['size']
  readonly bounds: ReturnType<typeof bounds>
}

export const table = { width: 1920, height: 1080 } as const
export const seats: readonly Seat[] = [0, 1, 2, 3]

const rect = (x: number, y: number, width: number, height: number): Rect => ({ x, y, width, height })

const turnAround = ({ x, y, width, height }: Rect) =>
  rect(table.width - x - width, table.height - y - height, width, height)

const southAreas = (trayX: number, islandX: number, badgeX: number): SeatAreas => ({
  tray: rect(trayX, 552, 192, 408),
  island: rect(islandX, 552, 504, 504),
  name: rect(trayX, 552, 192, 40),
  well: rect(trayX + 8, 608, 176, 240),
  rotate: rect(trayX + 8, 864, 176, 88),
  badge: rect(badgeX, 968, 88, 88),
})

const northAreas = (opposite: SeatAreas): SeatAreas => ({
  tray: turnAround(opposite.tray),
  island: turnAround(opposite.island),
  name: turnAround(opposite.name),
  well: turnAround(opposite.well),
  rotate: turnAround(opposite.rotate),
  badge: turnAround(opposite.badge),
})

const southWest = southAreas(24, 240, 120)
const southEast = southAreas(1704, 1176, 1712)

/** A Piece is about 176 pixels wide, and a hand reaches 110 from its middle. Both stay clear of Board's settings button, which starts at x 1824. */
const northEastBadge = rect(1646, 24, 88, 88)

/** Seats run north-west, north-east, south-west, south-east. */
export const seatAreas = [northAreas(southEast), { ...northAreas(southWest), badge: northEastBadge }, southWest, southEast] as const

/** Pieces stand on neighboring tiles. One is about 48 mm wide (173 pixels), so 192 pixels from tile to tile leave 5 mm between two of them. */
const column = (x: number) => [208, 400, 592, 784].map(y => rect(x, y, 176, 88))
export const draftSlots = { left: column(768), right: column(976) } as const
export type Column = keyof typeof draftSlots
/** Everything that a Piece on a tile can cover. */
export const rowArea = rect(746, 156, 428, 768)

/** The gap of 24 pixels between the reach of two tiles belongs to neither. */
export function slotUnder(slots: readonly Rect[], point: Point): number | undefined {
  const index = slots.findIndex(({ x, y, width, height }) =>
    Math.abs(point.x - x - width / 2) <= 104 && Math.abs(point.y - y - height / 2) <= 84)
  return index < 0 ? undefined : index
}

const southHomes = [rect(0, 960, 232, 120), rect(1688, 960, 232, 120)] as const
/** Around each large pawn, at the table's edge: where a player's Piece waits during the game. */
export const homes = [turnAround(southHomes[1]), rect(1574, 0, 232, 120), ...southHomes] as const

const southCorners = [rect(0, 540, 752, 540), rect(1168, 540, 752, 540)] as const
export const quarters = [turnAround(southCorners[1]), turnAround(southCorners[0]), ...southCorners] as const

const facing = (south: Rect): Readonly<Record<Side, Rect>> => ({ north: turnAround(south), south })

export const sides: readonly Side[] = ['north', 'south']
export const controls = {
  strip: facing(rect(768, 922, 384, 150)),
  soundInPlay: facing(rect(768, 1024, 72, 48)),
  newGame: facing(rect(856, 1024, 160, 48)),
  /** Over an island and not over the row, where Pieces stand. */
  question: facing(rect(300, 608, 384, 392)),
  keep: facing(rect(324, 772, 336, 88)),
  end: facing(rect(324, 884, 336, 88)),
  roundNote: { north: rect(976, 208, 176, 316), south: rect(976, 556, 176, 316) },
  verdict: facing(rect(768, 860, 384, 112)),
  sound: facing(rect(768, 976, 72, 72)),
  title: facing(rect(768, 548, 384, 88)),
  pickWith: facing(rect(768, 640, 384, 28)),
  fingers: facing(rect(768, 672, 186, 68)),
  pieces: facing(rect(966, 672, 186, 68)),
  five: facing(rect(768, 752, 186, 64)),
  seven: facing(rect(966, 752, 186, 64)),
  centered: facing(rect(768, 828, 384, 56)),
  complete: facing(rect(768, 896, 384, 56)),
  start: facing(rect(856, 964, 296, 88)),
  result: facing(rect(768, 548, 384, 288)),
  again: facing(rect(852, 976, 144, 72)),
  change: facing(rect(1008, 976, 144, 72)),
} as const

export const isTurned = (seat: Seat) => seat < 2

export const contains = ({ x, y, width, height }: Rect, point: Point) =>
  point.x >= x && point.x < x + width && point.y >= y && point.y < y + height

export const squareSize = (size: Island['size']) => size === 5 ? 72 : 56

const middleOf = ({ minX, maxX, minY, maxY }: IslandFrame['bounds']): Point =>
  ({ x: (minX + maxX) / 2, y: (minY + maxY) / 2 })

function windowOf({ seat, size, bounds }: IslandFrame) {
  const { x, y, width, height } = seatAreas[seat].island
  return {
    center: { x: x + width / 2, y: y + height / 2 },
    middle: middleOf(bounds),
    scale: isTurned(seat) ? -squareSize(size) : squareSize(size),
  }
}

/** The table pixel at the center of a cell. */
export function cellToTable(frame: IslandFrame, cell: Cell): Point {
  const { center, middle, scale } = windowOf(frame)
  return { x: center.x + (cell.x - middle.x) * scale, y: center.y + (cell.y - middle.y) * scale }
}

const doneCells = { 5: 2, 7: 3 } as const

/** Where Done stands in the last round: on the free water nearest to the tile, so it hides no land. */
export function doneArea(seat: Seat, island: Island, placement: Placement): Rect {
  const frame = { seat, size: island.size, bounds: bounds(island) }
  const middle = middleOf(frame.bounds)
  const length = doneCells[island.size]
  const reach = seatAreas[seat].island.width / squareSize(island.size) / 2
  const tile = cellsOf(placement)
  const center = { x: (tile[0].x + tile[1].x) / 2, y: (tile[0].y + tile[1].y) / 2 }
  const taken = new Set(['0,0', ...island.squares.keys(), ...tile.map(keyOf)])
  const west = Math.ceil(middle.x - reach + 0.5)
  const north = Math.ceil(middle.y - reach + 0.5)
  const spots: { readonly first: Cell; readonly last: Cell; readonly distance: number }[] = []
  for (let y = north; y <= middle.y + reach - 0.5; y++) {
    for (let x = west; x + length - 1 <= middle.x + reach - 0.5; x++) {
      const cells = Array.from({ length }, (_, step) => ({ x: x + step, y }))
      if (cells.some(cell => taken.has(keyOf(cell)))) continue
      const distance = Math.hypot(x + (length - 1) / 2 - center.x, y - center.y)
      spots.push({ first: { x, y }, last: { x: x + length - 1, y }, distance })
    }
  }
  const [nearest] = spots.sort((a, b) => a.distance - b.distance || b.first.y - a.first.y)
  if (!nearest) throw new Error('An island always has free water around it')
  const [a, b] = [cellToTable(frame, nearest.first), cellToTable(frame, nearest.last)]
  const size = squareSize(island.size)
  return rect(Math.min(a.x, b.x) - size / 2, a.y - size / 2, length * size, size)
}

/** The nearest cell, even for a point outside the island window. */
export function tableToCell(frame: IslandFrame, point: Point): Cell {
  const { center, middle, scale } = windowOf(frame)
  const nearest = (offset: number, from: number) => Math.floor(offset / scale + from + 0.5)
  return { x: nearest(point.x - center.x, middle.x), y: nearest(point.y - center.y, middle.y) }
}

/** The table pixel at the center of a dragged tile's first square, given the center of the square being held. */
export function firstSquareCenter(
  { seat, size, held, turn, x, y }: Pick<IslandFrame, 'seat' | 'size'> & Point & { readonly held: 0 | 1; readonly turn: Turn },
): Point {
  const offset = cellsOf({ at: { x: 0, y: 0 }, turn })[held]
  const scale = isTurned(seat) ? -squareSize(size) : squareSize(size)
  return { x: x - offset.x * scale, y: y - offset.y * scale }
}
