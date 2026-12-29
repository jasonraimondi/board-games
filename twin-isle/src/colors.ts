import type { Seat } from './types.ts'

export type PieceColor = 'purple' | 'orange' | 'pink' | 'yellow'
export type GlyphColors = ReadonlyMap<number, PieceColor>

const allColors: readonly PieceColor[] = ['purple', 'orange', 'pink', 'yellow']

/** What the screen calls each color, and so the player who has a Piece of it. */
export const colorNames: Readonly<Record<PieceColor, string>> = { purple: 'Purple', orange: 'Orange', pink: 'Pink', yellow: 'Yellow' }

/** Which color each Arcade Piece has, by the number that Board reads from its base. The numbers are not published. These were read on Board: first the Robot, then the Spaceship. */
export const arcadeColors: GlyphColors = new Map<number, PieceColor>([
  [2, 'purple'], [7, 'purple'],
  [3, 'orange'], [8, 'orange'],
  [4, 'pink'], [5, 'pink'],
  [1, 'yellow'], [6, 'yellow'],
])

/** A seat has the color of its Piece. One without a Piece keeps a color that nobody's Piece has. */
export function colorSeats(seats: readonly Seat[], colorOfPiece: (seat: Seat) => PieceColor | undefined, before: ReadonlyMap<Seat, PieceColor>) {
  const colors = new Map<Seat, PieceColor>()
  const used = new Set<PieceColor>()
  const give = (seat: Seat, color: PieceColor | undefined) => {
    if (!color || colors.has(seat) || used.has(color)) return
    colors.set(seat, color)
    used.add(color)
  }
  for (const seat of seats) give(seat, colorOfPiece(seat))
  for (const seat of seats) give(seat, before.get(seat))
  for (const seat of seats) give(seat, allColors.find(color => !used.has(color)))
  const isSame = colors.size === before.size && [...colors].every(([seat, color]) => before.get(seat) === color)
  return isSame ? before : colors
}
