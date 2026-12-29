import { hasPieceToPick, type App } from './app.ts'
import { isLegal, legalPlacements } from './island.ts'
import { tileToPlace, turnOf } from './match.ts'
import { dragOf, moveOf, type Plan } from './plan.ts'
import type { Match, Seat } from './types.ts'

export const seatNames = ['Coral', 'Amber', 'Indigo', 'Plum'] as const

type Step = 'pick' | 'picked' | 'pickPiece' | 'pickEitherWay' | 'aiming' | 'pickAgain' | 'pickedPiece' | 'drag' | 'drop' | 'fix' | 'done' | 'pickInstead' | 'goesAway'
/** What to touch next. `island` is where a tile in the hand should go. */
export type Target = 'slots' | 'tile' | 'island' | 'rotate' | 'done'
/** `action` is for the whole table, and `say` is for the player whose turn it is. */
type Lines = { readonly action: string; readonly hint?: string; readonly say: string; readonly target?: Target }

const steps: Readonly<Record<Step, Lines>> = {
  pick: { action: 'Pick a tile', say: 'Pick a tile', target: 'slots' },
  picked: { action: 'Picked!', hint: 'Tap another to change', say: 'Picked! Tap another to change', target: 'slots' },
  pickPiece: { action: 'Pick a tile', hint: 'Put your Piece on it', say: 'Put your Piece on a tile', target: 'slots' },
  pickEitherWay: { action: 'Pick a tile', hint: 'Use a Piece or a finger', say: 'Put your Piece on a tile, or tap one', target: 'slots' },
  aiming: { action: 'Pick a tile', hint: 'Keep your Piece still', say: 'Keep your Piece still', target: 'slots' },
  pickAgain: { action: 'Pick a tile', hint: 'Lift your Piece first', say: 'Lift your Piece. Then put it on a tile', target: 'slots' },
  pickedPiece: { action: 'Picked!', hint: 'Move it to change', say: 'Picked! Move your Piece to change', target: 'slots' },
  drag: { action: 'Place your tile', say: 'Drag this onto your island', target: 'tile' },
  drop: { action: 'Place your tile', say: 'Drop it where it fits', target: 'island' },
  fix: { action: 'Place your tile', say: 'It does not fit here. Rotate or move it', target: 'rotate' },
  done: { action: 'Tap Done', say: 'Tap Done on your island', target: 'done' },
  pickInstead: { action: 'Pick a tile', say: 'No room for your tile. Pick a new one', target: 'slots' },
  goesAway: { action: 'No room', hint: 'The tile goes away', say: 'No room. This tile goes away' },
}

type Moment = Pick<App, 'match' | 'plan' | 'isAgain'> & Partial<Pick<App, 'pieces' | 'strays'>> & { readonly match: Match }

/** Where the seat's own tile is, whether or not it is the seat's turn. */
function tileState(match: Match, plan: Plan, seat: Seat) {
  const tile = tileToPlace(match, seat)
  const island = match.players.find(player => player.seat === seat)?.island
  if (!tile || !island) return 'none'
  if (legalPlacements(island, tile).length === 0) return 'stuck'
  if (dragOf(plan, seat)) return 'held'
  const { placement } = moveOf(plan, seat)
  if (!placement) return 'waiting'
  return isLegal(island, tile, placement) ? 'fits' : 'misfit'
}

function stepOf(match: Match, plan: Plan, seat: Seat): Step {
  const hasClaim = moveOf(plan, seat).claim !== undefined
  const isLastRound = match.phase.kind === 'playing' && match.next.length === 0
  switch (tileState(match, plan, seat)) {
    case 'none': return hasClaim ? 'picked' : 'pick'
    case 'stuck': return isLastRound ? 'goesAway' : hasClaim ? 'picked' : 'pickInstead'
    case 'held': return 'drop'
    case 'waiting': return 'drag'
    case 'misfit': return 'fix'
    case 'fits': return isLastRound ? 'done' : hasClaim ? 'picked' : 'pick'
  }
}

function activeStep({ match, plan, pieces, strays = [] }: Moment, seat: Seat): Step {
  const step = stepOf(match, plan, seat)
  if (!pieces || pieces.owners.size === 0) return step
  if (!hasPieceToPick({ match, pieces })) return step === 'pick' ? 'pickEitherWay' : step
  if (step !== 'pick' && step !== 'picked' && step !== 'pickInstead') return step
  if (pieces.aim && pieces.aim.slot !== moveOf(plan, seat).claim) return 'aiming'
  if (step === 'picked') return 'pickedPiece'
  return strays.some(stray => stray.seat === seat && stray.advice === 'again') ? 'pickAgain' : 'pickPiece'
}

export type TurnGuide = {
  readonly seat: Seat
  readonly title: string
  readonly action: string
  readonly hint?: string
  readonly target?: Target
  /** The seats that act after this one, in order, until the round ends. */
  readonly then: readonly Seat[]
}

function seatsAfter({ phase, current }: Match): readonly Seat[] {
  if (phase.kind === 'opening') return phase.pawns.slice(1)
  return phase.kind === 'over' ? []
    : current.slice(phase.slot + 1).flatMap(({ claimedBy }) => claimedBy === undefined ? [] : [claimedBy])
}

/** What the whole table is waiting for. Absent when the match is over. */
export function turnGuide(moment: Moment): TurnGuide | undefined {
  const { match, isAgain } = moment
  const seat = turnOf(match)?.seat
  if (seat === undefined) return undefined
  const { action, hint, target } = steps[activeStep(moment, seat)]
  return { seat, title: isAgain ? `${seatNames[seat]} again` : seatNames[seat], action, hint, target, then: seatsAfter(match) }
}

export type TrayGuide = { readonly heading: string; readonly say: string; readonly target?: Target }

export function trayGuide(moment: Moment, seat: Seat): TrayGuide {
  if (turnOf(moment.match)?.seat !== seat) return { heading: seatNames[seat], say: waitingWords(moment, seat) }
  const { say, target } = steps[activeStep(moment, seat)]
  return { heading: moment.isAgain ? 'Go again' : 'Your turn', say, target }
}

function waitingWords({ match, plan, strays = [] }: Moment, seat: Seat) {
  if (strays.some(stray => stray.seat === seat)) return 'Take your Piece back'
  switch (tileState(match, plan, seat)) {
    case 'waiting': return 'You can place this now'
    case 'held': return steps.drop.say
    case 'misfit': return steps.fix.say
    case 'fits': return 'Ready'
    case 'stuck': return 'No room for this tile'
    case 'none':
      if (match.phase.kind === 'opening') return match.phase.pawns.includes(seat) ? 'You pick soon' : 'Picked'
      return match.next.length > 0 ? 'Placed' : 'All placed'
  }
}

/** The two rounds that work differently, explained in the space where the next column would be. */
export function roundNote({ phase, next, players }: Match): { readonly title: string; readonly text: string } | undefined {
  const isDuel = players.length === 2
  if (phase.kind === 'opening') {
    return { title: 'Opening', text: `Everyone picks ${isDuel ? 'two tiles' : 'one tile'}. The order is random.` }
  }
  if (phase.kind === 'playing' && next.length === 0) {
    return { title: 'Last round', text: `Place your last ${isDuel ? 'tiles' : 'tile'}. There is nothing left to pick.` }
  }
}
