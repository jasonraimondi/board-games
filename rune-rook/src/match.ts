export type Side = 0 | 1
export type Kind = 'pawn' | 'knight' | 'bishop' | 'rook' | 'queen' | 'king' | 'stone' | 'crowned'
export type Piece = { readonly id: number; readonly side: Side; readonly kind: Kind }
export type Cells = readonly (Piece | undefined)[]
export type Move = {
  from: number
  to: number
  taken?: number
  promote?: Kind
  rook?: { from: number; to: number }
}
export type Result = { winner?: Side; reason: string }

/** Squares run 0-63 from the top left. Side 0 starts at the bottom and moves up. */
export interface Match {
  readonly cells: Cells
  readonly turn: Side
  readonly moves: readonly Move[]
  readonly check?: number
  readonly result?: Result
  play(move: Move): Match
}

export type Direction = readonly [row: number, column: number]
export const straight: readonly Direction[] = [[-1, 0], [0, 1], [1, 0], [0, -1]]
export const diagonal: readonly Direction[] = [[-1, -1], [-1, 1], [1, 1], [1, -1]]

export const rowOf = (square: number) => square >> 3
export const columnOf = (square: number) => square & 7
export const other = (side: Side): Side => side === 0 ? 1 : 0
export const forward = (side: Side) => side === 0 ? -1 : 1
export const farRow = (side: Side) => side === 0 ? 0 : 7
export const isDark = (square: number) => (rowOf(square) + columnOf(square)) % 2 === 1

export function step(from: number, [rows, columns]: Direction) {
  const row = rowOf(from) + rows
  const column = columnOf(from) + columns
  return row >= 0 && row < 8 && column >= 0 && column < 8 ? row * 8 + column : undefined
}

export function applyMove(cells: Cells, { from, to, taken, promote, rook }: Move): Cells {
  const next = [...cells]
  const piece = next[from]!
  next[from] = undefined
  if (taken !== undefined) next[taken] = undefined
  next[to] = promote ? { ...piece, kind: promote } : piece
  if (rook) {
    next[rook.to] = next[rook.from]
    next[rook.from] = undefined
  }
  return next
}
