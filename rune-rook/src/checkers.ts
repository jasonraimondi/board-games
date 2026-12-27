import {
  applyMove, diagonal, farRow, forward, isDark, other, rowOf, step,
  type Cells, type Match, type Move, type Piece, type Result, type Side,
} from './match.ts'

const quietLimit = 80

function movesFrom(cells: Cells, from: number) {
  const { kind, side } = cells[from]!
  const slides: Move[] = []
  const jumps: Move[] = []
  for (const direction of diagonal) {
    if (kind === 'stone' && direction[0] !== forward(side)) continue
    const near = step(from, direction)
    if (near === undefined) continue
    const far = step(near, direction)
    if (!cells[near]) slides.push({ from, to: near })
    else if (cells[near].side !== side && far !== undefined && !cells[far]) {
      jumps.push({ from, to: far, taken: near })
    }
  }
  const crown = (move: Move): Move => kind === 'stone' && rowOf(move.to) === farRow(side)
    ? { ...move, promote: 'crowned' } : move
  return { slides: slides.map(crown), jumps: jumps.map(crown) }
}

function legalMoves(cells: Cells, turn: Side) {
  const all = [...cells.entries()]
    .filter(([, piece]) => piece?.side === turn)
    .map(([from]) => movesFrom(cells, from))
  const jumps = all.flatMap(moves => moves.jumps)
  return jumps.length ? jumps : all.flatMap(moves => moves.slides)
}

export class Checkers implements Match {
  readonly cells: Cells
  readonly turn: Side
  readonly moves: readonly Move[]
  readonly result?: Result
  private readonly quiet: number

  constructor(cells: Cells, turn: Side, quiet = 0, chain?: number) {
    this.cells = cells
    this.turn = turn
    this.quiet = quiet
    this.moves = chain === undefined ? legalMoves(cells, turn) : movesFrom(cells, chain).jumps
    if (this.moves.length === 0) {
      const wiped = !cells.some(piece => piece?.side === turn)
      this.result = { winner: other(turn), reason: wiped ? 'Every enemy stone is rubble' : 'No moves left' }
    } else if (quiet >= quietLimit) {
      this.result = { reason: 'Forty moves each without a capture or an advance' }
    }
  }

  static start() {
    const cells = Array.from({ length: 64 }, (_, id): Piece | undefined => {
      if (!isDark(id) || rowOf(id) === 3 || rowOf(id) === 4) return undefined
      return { id, side: rowOf(id) < 3 ? 1 : 0, kind: 'stone' }
    })
    return new Checkers(cells, 1)
  }

  play(move: Move) {
    const cells = applyMove(this.cells, move)
    const advanced = this.cells[move.from]!.kind === 'stone' || move.taken !== undefined
    const quiet = advanced ? 0 : this.quiet + 1
    const continues = move.taken !== undefined && !move.promote && movesFrom(cells, move.to).jumps.length > 0
    return continues
      ? new Checkers(cells, this.turn, quiet, move.to)
      : new Checkers(cells, other(this.turn), quiet)
  }
}
