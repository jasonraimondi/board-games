import { hasPiece, type App } from './app.ts'
import { colorNames } from './colors.ts'
import { isLegal, legalPlacements } from './island.ts'
import { tileToPlace, turnOf } from './match.ts'
import { dragOf, moveOf, type Plan } from './plan.ts'
import type { Setup } from './setup.ts'
import type { Match, Seat } from './types.ts'

export const seatNames = ['Coral', 'Amber', 'Indigo', 'Plum'] as const

/** A player is called by the color of their Piece, or by the name of their seat. */
export const nameOf = ({ colors }: Partial<Pick<App, 'colors'>>, seat: Seat): string => {
  const color = colors?.get(seat)
  return color ? colorNames[color] : seatNames[seat]
}

type Step = 'pick' | 'picked' | 'pickPiece' | 'movePiece' | 'pickEitherWay' | 'aiming' | 'pickAgain' | 'pickedPiece' | 'drag' | 'drop' | 'fix' | 'done' | 'pickInstead' | 'goesAway'
/** What to touch next. `island` is where a tile in the hand should go. */
export type Target = 'slots' | 'tile' | 'island' | 'rotate' | 'done'
/** `action` is for the whole table, and `say` is for the player whose turn it is. */
type Lines = { readonly action: string; readonly hint?: string; readonly say: string; readonly target?: Target }

const steps: Readonly<Record<Step, Lines>> = {
  pick: { action: 'Pick a tile', say: 'Pick a tile', target: 'slots' },
  picked: { action: 'Picked!', hint: 'Tap another to change', say: 'Picked! Tap another to change', target: 'slots' },
  pickPiece: { action: 'Pick a tile', hint: 'Put your Piece on it', say: 'Put your Piece on a tile', target: 'slots' },
  movePiece: { action: 'Pick a tile', hint: 'Move your Piece to it', say: 'Move your Piece to a new tile', target: 'slots' },
  pickEitherWay: { action: 'Pick a tile', hint: 'Use a Piece or a finger', say: 'Put your Piece on a tile, or tap one', target: 'slots' },
  aiming: { action: 'Pick a tile', hint: 'Keep your Piece still', say: 'Keep your Piece still', target: 'slots' },
  pickAgain: { action: 'Pick a tile', hint: 'Lift your Piece first', say: 'Lift your Piece. Then put it on a tile', target: 'slots' },
  pickedPiece: { action: 'Picked!', hint: 'Move it to change', say: 'Picked! Leave your Piece there', target: 'slots' },
  drag: { action: 'Picks next', hint: 'Place your tile first', say: 'Place your tile, then pick', target: 'tile' },
  drop: { action: 'Picks next', hint: 'Place your tile first', say: 'Drop it where it fits', target: 'island' },
  fix: { action: 'Picks next', hint: 'Place your tile first', say: 'It does not fit here. Rotate or move it', target: 'rotate' },
  done: { action: 'Tap Done', say: 'Tap Done on your island', target: 'done' },
  pickInstead: { action: 'Pick a tile', say: 'No room for your tile. Pick a new one', target: 'slots' },
  goesAway: { action: 'No room', hint: 'The tile goes away', say: 'No room. This tile goes away' },
}

type Moment = Pick<App, 'match' | 'plan' | 'isAgain'> & Partial<Pick<App, 'pieces' | 'strays' | 'colors' | 'glyphColors'>> & { readonly match: Match }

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

function activeStep(moment: Moment, seat: Seat): Step {
  const { match, plan, pieces, colors, strays = [] } = moment
  const step = stepOf(match, plan, seat)
  if (!pieces || !colors || colors.size === 0) return step
  if (!hasPiece(moment, seat)) return step === 'pick' ? 'pickEitherWay' : step
  if (step !== 'pick' && step !== 'picked' && step !== 'pickInstead') return step
  if (pieces.aim && pieces.aim.slot !== moveOf(plan, seat).claim) return 'aiming'
  if (step === 'picked') return 'pickedPiece'
  if (strays.some(stray => stray.seat === seat && stray.advice === 'again')) return 'pickAgain'
  return match.phase.kind === 'opening' ? 'pickPiece' : 'movePiece'
}

export type TurnGuide = {
  readonly seat: Seat
  readonly title: string
  readonly action: string
  readonly hint?: string
  readonly target?: Target
  /** The seats that act after this one, in order, until the round ends. */
  readonly then: readonly Seat[]
  /** Set in the last round while the table waits for all of these seats and not for one alone. */
  readonly placing?: readonly Seat[]
}

function seatsAfter({ phase, current }: Match): readonly Seat[] {
  if (phase.kind === 'opening') return phase.pawns.slice(1)
  return phase.kind === 'over' ? []
    : current.slice(phase.slot + 1).flatMap(({ claimedBy }) => claimedBy === undefined ? [] : [claimedBy])
}

const canPlace = (match: Match, plan: Plan, seat: Seat) =>
  ['waiting', 'held', 'misfit'].includes(tileState(match, plan, seat))

/** In the last round nobody picks, so the turn matters only from Done on. Until then all players just place. */
const isSharedStep = ({ match, plan }: Moment) =>
  match.phase.kind === 'playing' && match.next.length === 0 && canPlace(match, plan, turnOf(match)!.seat)

/** What the whole table is waiting for. Absent when the match is over. */
export function turnGuide(moment: Moment): TurnGuide | undefined {
  const { match, isAgain } = moment
  const seat = turnOf(match)?.seat
  if (seat === undefined) return undefined
  const { action, hint, target } = steps[activeStep(moment, seat)]
  if (isSharedStep(moment)) {
    const placing = match.players.map(player => player.seat).filter(seat => canPlace(match, moment.plan, seat))
    return { seat, title: placing.length > 1 ? 'Last round' : nameOf(moment, seat), action: 'Place your tile', target, then: [], placing }
  }
  return { seat, title: isAgain ? `${nameOf(moment, seat)} again` : nameOf(moment, seat), action, hint, target, then: seatsAfter(match) }
}

/** `acts`: the one seat whose turn it is. `places`: free to place its tile now. `rests`: nothing to do. */
export type Role = 'acts' | 'places' | 'rests'
export type TrayGuide = { readonly role: Role; readonly heading: string; readonly say: string; readonly target?: Target }

export function trayGuide(moment: Moment, seat: Seat): TrayGuide {
  const { match, plan, isAgain } = moment
  if (turnOf(match)?.seat !== seat || isSharedStep(moment)) {
    return { role: canPlace(match, plan, seat) ? 'places' : 'rests', heading: nameOf(moment, seat), say: ownWords(moment, seat) }
  }
  const { say, target } = steps[activeStep(moment, seat)]
  const isPick = match.phase.kind === 'opening' || match.next.length > 0
  return { role: 'acts', heading: !isPick ? 'Your turn' : isAgain ? 'Pick again' : 'You pick', say, target }
}

/** For a seat that acts for itself, not for the table. */
function ownWords({ match, plan }: Moment, seat: Seat) {
  switch (tileState(match, plan, seat)) {
    case 'waiting': return 'Place your tile'
    case 'held': return steps.drop.say
    case 'misfit': return steps.fix.say
    case 'fits': return match.next.length > 0 ? 'Placed. You pick soon' : 'Placed'
    case 'stuck': return 'No room for this tile'
    case 'none':
      if (match.phase.kind === 'opening') return match.phase.pawns.includes(seat) ? 'You pick soon' : 'Your tile'
      return match.next.length > 0 ? 'Your next tile' : 'All placed'
  }
}

/** The two rounds that work differently, explained in the space where the next column would be. */
export function roundNote({ phase, next, players }: Match, pickWith: Setup['pickWith']): { readonly title: string; readonly text: string } | undefined {
  const isDuel = players.length === 2
  if (phase.kind === 'opening') {
    return { title: 'Opening', text: `Everyone picks ${!isDuel ? 'one tile' : pickWith === 'pieces' ? 'two tiles, one with each Piece' : 'two tiles'}. The order is random.` }
  }
  if (phase.kind === 'playing' && next.length === 0) {
    return { title: 'Last round', text: `Place your last ${isDuel ? 'tiles' : 'tile'}. ${pickWith === 'pieces' ? 'Take your Pieces off the row now.' : 'There is nothing left to pick.'}` }
  }
}
