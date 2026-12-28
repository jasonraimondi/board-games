import type { App } from './app.ts'
import { isLegal, legalPlacements } from './island.ts'
import { tileToPlace, turnOf } from './match.ts'
import { dragOf, moveOf, type Plan } from './plan.ts'
import type { Match, Seat } from './types.ts'

export const seatNames = ['Coral', 'Amber', 'Indigo', 'Plum'] as const

type Step = 'claim' | 'confirm' | 'drag' | 'drop' | 'fix' | 'claimNext' | 'finish' | 'claimBeforeDiscard' | 'discard'
/** What to touch next. `island` is where a tile in the hand should go. */
export type Target = 'slots' | 'tile' | 'island' | 'rotate' | 'done'
type Lines = { readonly say: string; readonly target: Target; readonly missing?: string; readonly doing: string }

const steps: Readonly<Record<Step, Lines>> = {
  claim: { say: 'Claim one of the open tiles', target: 'slots', missing: 'Claim a tile first', doing: 'claiming a tile' },
  confirm: { say: 'Tap Done, or claim another', target: 'done', doing: 'claiming a tile' },
  drag: { say: 'Drag this onto your island', target: 'tile', missing: 'Place your tile first', doing: 'placing a tile' },
  drop: { say: 'Drop it where it fits', target: 'island', missing: 'Place your tile first', doing: 'placing a tile' },
  fix: { say: 'It does not fit here. Rotate or move it', target: 'rotate', missing: 'Fix your tile first', doing: 'placing a tile' },
  claimNext: { say: 'Now claim your next tile', target: 'slots', missing: 'Claim a tile first', doing: 'claiming a tile' },
  finish: { say: 'All set. Tap Done', target: 'done', doing: 'finishing the turn' },
  claimBeforeDiscard: { say: 'No room. Claim your next tile', target: 'slots', missing: 'Claim, then discard', doing: 'claiming a tile' },
  discard: { say: 'No room. Tap Discard', target: 'done', doing: 'discarding a tile' },
}

type Moment = Pick<App, 'match' | 'plan' | 'isAgain'> & { readonly match: Match }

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
  const mustClaim = match.next.length > 0 && !hasClaim
  switch (tileState(match, plan, seat)) {
    case 'none': return hasClaim ? 'confirm' : 'claim'
    case 'stuck': return mustClaim ? 'claimBeforeDiscard' : 'discard'
    case 'held': return 'drop'
    case 'waiting': return 'drag'
    case 'misfit': return 'fix'
    case 'fits': return mustClaim ? 'claimNext' : 'finish'
  }
}

export type TurnGuide = { readonly seat: Seat; readonly title: string; readonly doing: string; readonly target: Target }

/** What the whole table is waiting for. Absent when the match is over. */
export function turnGuide({ match, plan, isAgain }: Moment): TurnGuide | undefined {
  const seat = turnOf(match)?.seat
  if (seat === undefined) return undefined
  const { doing, target } = steps[stepOf(match, plan, seat)]
  return { seat, title: isAgain ? `${seatNames[seat]} goes again` : `${seatNames[seat]}’s turn`, doing, target }
}

export type TrayGuide = {
  readonly heading: string
  readonly say: string
  /** Why Done is off. Absent when it is on. */
  readonly missing?: string
  readonly target?: Target
}

export function trayGuide(moment: Moment, seat: Seat): TrayGuide {
  const turn = turnGuide(moment)
  if (turn?.seat !== seat) {
    return {
      heading: seatNames[seat],
      say: waitingWords(moment, seat),
      missing: turn && `${seatNames[turn.seat]} is ${turn.doing}`,
    }
  }
  const { say, target, missing } = steps[stepOf(moment.match, moment.plan, seat)]
  return { heading: moment.isAgain ? 'Go again' : 'Your turn', say, target, missing }
}

function waitingWords({ match, plan }: Moment, seat: Seat) {
  switch (tileState(match, plan, seat)) {
    case 'waiting': return 'You can place this now'
    case 'held': return steps.drop.say
    case 'misfit': return steps.fix.say
    case 'fits': return 'Ready for your turn'
    case 'stuck': return 'No room. Discard it on your turn'
    case 'none':
      if (match.phase.kind === 'opening') return match.phase.pawns.includes(seat) ? 'Your pawn is still to come' : 'Claimed. Wait for the others'
      return match.next.length > 0 ? 'Placed. Wait for the next round' : 'All your tiles are placed'
  }
}

/** The two rounds that work differently, explained in the space where the next column would be. */
export function roundNote({ phase, next, players }: Match): { readonly title: string; readonly text: string } | undefined {
  const isDuel = players.length === 2
  if (phase.kind === 'opening') {
    return { title: 'Opening', text: `Pawns are drawn in random order. Each claims one tile.${isDuel ? ' You have two each.' : ''}` }
  }
  if (phase.kind === 'playing' && next.length === 0) {
    return { title: 'Last round', text: `Place your last ${isDuel ? 'tiles' : 'tile'}. There is nothing left to claim.` }
  }
}
