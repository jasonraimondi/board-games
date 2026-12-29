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

/** Seats run north-west, north-east, south-west, south-east. */
export const seatAreas = [northAreas(southEast), northAreas(southWest), southWest, southEast] as const

const column = (x: number) => [244, 412, 580, 748].map(y => rect(x, y, 176, 88))
export const draftSlots = { current: column(768), next: column(976) } as const

const facing = (south: Rect): Readonly<Record<Side, Rect>> => ({ north: turnAround(south), south })

export const sides: readonly Side[] = ['north', 'south']
export const controls = {
  strip: facing(rect(768, 860, 384, 196)),
  sound: facing(rect(768, 976, 72, 72)),
  newGame: facing(rect(872, 976, 176, 72)),
  question: facing(rect(768, 344, 384, 392)),
  keep: facing(rect(792, 508, 336, 88)),
  end: facing(rect(792, 620, 336, 88)),
  roundNote: { north: rect(976, 244, 176, 280), south: rect(976, 556, 176, 280) },
  title: facing(rect(768, 552, 384, 96)),
  five: facing(rect(768, 664, 186, 80)),
  seven: facing(rect(966, 664, 186, 80)),
  centered: facing(rect(768, 760, 384, 80)),
  complete: facing(rect(768, 856, 384, 80)),
  start: facing(rect(856, 960, 296, 88)),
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
