import {
  applyMove, diagonal, farRow, forward, isDark, other, rowOf, step, straight,
  type Cells, type Direction, type Kind, type Match, type Move, type Piece, type Result, type Side,
} from './match.ts'

const letters: Record<string, Kind> = {
  p: 'pawn', n: 'knight', b: 'bishop', r: 'rook', q: 'queen', k: 'king',
}
const leaps: readonly Direction[] = [
  [-2, -1], [-2, 1], [-1, 2], [1, 2], [2, 1], [2, -1], [1, -2], [-1, -2],
]
const promotions: readonly Kind[] = ['queen', 'rook', 'bishop', 'knight']
const rightsLostAt: Record<number, string> = { 0: 'q', 4: 'kq', 7: 'k', 56: 'Q', 60: 'KQ', 63: 'K' }

function directions({ kind, side }: Piece): readonly Direction[] {
  switch (kind) {
    case 'pawn': return [[forward(side), -1], [forward(side), 1]]
    case 'knight': return leaps
    case 'bishop': return diagonal
    case 'rook': return straight
    default: return [...straight, ...diagonal]
  }
}

function attacks(cells: Cells, from: number) {
  const piece = cells[from]!
  const slides = piece.kind === 'bishop' || piece.kind === 'rook' || piece.kind === 'queen'
  const reached: number[] = []
  for (const direction of directions(piece)) {
    let to = step(from, direction)
    while (to !== undefined) {
      reached.push(to)
      if (cells[to] || !slides) break
      to = step(to, direction)
    }
  }
  return reached
}

function isAttacked(cells: Cells, square: number, by: Side) {
  return cells.some((piece, from) => piece?.side === by && attacks(cells, from).includes(square))
}

const findKing = (cells: Cells, side: Side) =>
  cells.findIndex(piece => piece?.kind === 'king' && piece.side === side)

type Position = {
  cells: Cells
  turn: Side
  rights: string
  passant?: number
  quiet: number
  seen: readonly string[]
}

function pawnMoves({ cells, passant }: Position, from: number): Move[] {
  const { side } = cells[from]!
  const ahead: Direction = [forward(side), 0]
  const moves: Move[] = []
  const one = step(from, ahead)!
  if (!cells[one]) {
    moves.push({ from, to: one })
    const two = step(one, ahead)
    if (rowOf(from) === farRow(other(side)) + forward(side) && !cells[two!]) moves.push({ from, to: two! })
  }
  for (const to of attacks(cells, from)) {
    if (cells[to] && cells[to].side !== side) moves.push({ from, to, taken: to })
    else if (to === passant) moves.push({ from, to, taken: to - 8 * forward(side) })
  }
  return moves.flatMap(move => rowOf(move.to) === farRow(side)
    ? promotions.map(promote => ({ ...move, promote })) : [move])
}

function castles({ cells, turn, rights }: Position): Move[] {
  const from = turn === 0 ? 60 : 4
  const safe = (square: number) => !isAttacked(cells, square, other(turn))
  const wings = [
    { right: 'k', to: from + 2, rook: { from: from + 3, to: from + 1 }, between: [from + 1, from + 2] },
    { right: 'q', to: from - 2, rook: { from: from - 4, to: from - 1 }, between: [from - 1, from - 2, from - 3] },
  ]
  return wings
    .filter(({ right, to, rook, between }) => rights.includes(turn === 0 ? right.toUpperCase() : right)
      && between.every(square => !cells[square]) && [from, rook.to, to].every(safe))
    .map(({ to, rook }) => ({ from, to, rook }))
}

function legalMoves(position: Position): Move[] {
  const { cells, turn } = position
  const moves = castles(position)
  for (const [from, piece] of cells.entries()) {
    if (piece?.side !== turn) continue
    if (piece.kind === 'pawn') moves.push(...pawnMoves(position, from))
    else {
      for (const to of attacks(cells, from)) {
        if (!cells[to]) moves.push({ from, to })
        else if (cells[to].side !== turn) moves.push({ from, to, taken: to })
      }
    }
  }
  return moves.filter(move => {
    const next = applyMove(cells, move)
    return !isAttacked(next, findKing(next, turn), other(turn))
  })
}

function cannotMate(cells: Cells) {
  const army = [...cells.entries()].filter(([, piece]) => piece && piece.kind !== 'king')
  if (army.length <= 1) return army.every(([, piece]) => piece!.kind === 'bishop' || piece!.kind === 'knight')
  return army.every(([square, piece]) => piece!.kind === 'bishop' && isDark(square) === isDark(army[0][0]))
}

export class Chess implements Match {
  readonly cells: Cells
  readonly turn: Side
  readonly moves: readonly Move[]
  readonly check?: number
  readonly result?: Result
  private readonly position: Position

  private constructor(position: Position) {
    this.cells = position.cells
    this.turn = position.turn
    this.moves = legalMoves(position)
    const king = findKing(this.cells, this.turn)
    if (isAttacked(this.cells, king, other(this.turn))) this.check = king

    const passant = this.moves.some(move => move.taken !== undefined && move.taken !== move.to)
    const board = this.cells.map(piece => piece ? `${piece.side}${piece.kind}` : '').join()
    const key = [board, this.turn, position.rights, passant && position.passant].join('|')
    this.position = { ...position, seen: [...position.seen, key] }
    this.result = this.judge(key)
  }

  static fromFen(fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1') {
    const [board, turn, rights, passant, quiet] = fen.split(' ')
    const cells = [...board.replaceAll('/', '').replace(/\d/g, count => ' '.repeat(Number(count)))]
      .map((letter, id): Piece | undefined => letter === ' ' ? undefined : {
        id, side: letter === letter.toLowerCase() ? 1 : 0, kind: letters[letter.toLowerCase()],
      })
    return new Chess({
      cells,
      turn: turn === 'w' ? 0 : 1,
      rights,
      passant: passant === '-' ? undefined : (8 - Number(passant[1])) * 8 + 'abcdefgh'.indexOf(passant[0]),
      quiet: Number(quiet),
      seen: [],
    })
  }

  play(move: Move) {
    const { rights, quiet, seen } = this.position
    const pawn = this.cells[move.from]!.kind === 'pawn'
    const lost = (rightsLostAt[move.from] ?? '') + (rightsLostAt[move.to] ?? '')
    const irreversible = pawn || move.taken !== undefined
    return new Chess({
      cells: applyMove(this.cells, move),
      turn: other(this.turn),
      rights: [...rights].filter(right => !lost.includes(right)).join(''),
      passant: pawn && Math.abs(move.to - move.from) === 16 ? (move.from + move.to) / 2 : undefined,
      quiet: irreversible ? 0 : quiet + 1,
      seen: irreversible ? [] : seen,
    })
  }

  private judge(key: string): Result | undefined {
    if (this.moves.length === 0) {
      return this.check === undefined ? { reason: 'Stalemate' } : { winner: other(this.turn), reason: 'Checkmate' }
    }
    if (cannotMate(this.cells)) return { reason: 'Too few pieces left for checkmate' }
    if (this.position.quiet >= 100) return { reason: 'Fifty moves without a capture or pawn move' }
    if (this.position.seen.filter(seen => seen === key).length === 3) return { reason: 'The same position came up three times' }
  }
}
