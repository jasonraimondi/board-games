import { cellsOf, type bounds } from './island.ts'
import type { Cell, Island, Seat, Turn } from './types.ts'

export type Point = { readonly x: number; readonly y: number }
export type Rect = Point & { readonly width: number; readonly height: number }
export type SeatAreas = Readonly<Record<'tray' | 'island' | 'name' | 'well' | 'rotate' | 'done', Rect>>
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

const southAreas = (trayX: number, islandX: number): SeatAreas => ({
  tray: rect(trayX, 552, 192, 408),
  island: rect(islandX, 552, 504, 504),
  name: rect(trayX, 552, 192, 40),
  well: rect(trayX + 16, 608, 160, 160),
  rotate: rect(trayX + 8, 784, 176, 72),
  done: rect(trayX + 8, 872, 176, 88),
})

const northAreas = (opposite: SeatAreas): SeatAreas => ({
  tray: turnAround(opposite.tray),
  island: turnAround(opposite.island),
  name: turnAround(opposite.name),
  well: turnAround(opposite.well),
  rotate: turnAround(opposite.rotate),
  done: turnAround(opposite.done),
})

const southWest = southAreas(24, 240)
const southEast = southAreas(1704, 1176)

/** Seats run north-west, north-east, south-west, south-east. */
export const seatAreas = [northAreas(southEast), northAreas(southWest), southWest, southEast] as const

const column = (x: number) => [244, 412, 580, 748].map(y => rect(x, y, 176, 88))
export const draftSlots = { current: column(768), next: column(976) } as const

const southStrip = rect(768, 860, 384, 196)
const southMenu = rect(872, 976, 176, 72)
export const centerStrips = { north: turnAround(southStrip), south: southStrip } as const
export const menuButtons = { north: turnAround(southMenu), south: southMenu } as const

const southPanel = {
  panel: rect(768, 244, 384, 592),
  choices: [308, 412, 516, 620].map(y => rect(792, y, 336, 88)),
  close: rect(792, 732, 336, 80),
}
export const newGamePanels = {
  north: {
    panel: turnAround(southPanel.panel),
    choices: southPanel.choices.map(turnAround),
    close: turnAround(southPanel.close),
  },
  south: southPanel,
} as const
export const resultAreas = { north: rect(768, 244, 384, 288), south: rect(768, 548, 384, 288) } as const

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
