import type { Refused } from './app.ts'
import { colorNames } from './colors.ts'
import { nameOf, roundNote, type TurnGuide } from './guide.ts'
import { result, type PlayerScore } from './match.ts'
import { allowsLargeIslands, canStart, type Setup } from './setup.ts'
import type { Match, Seat } from './types.ts'

export const pawn = (seat: Seat, state = '') =>
  `<svg class="pawn ${state}" data-seat="${seat}" viewBox="0 0 56 56" aria-hidden="true"><use href="#pawn-${seat}"/></svg>`

export function titleMarkup(setup: Setup) {
  const hint = canStart(setup) ? `${setup.seats.length} players${setup.pickWith === 'pieces' && setup.seats.length === 2 ? ', two Pieces each' : ''}`
    : setup.pickWith === 'pieces' ? 'Put 2 to 4 Pieces in the rings' : 'Tap 2 to 4 corners to sit'
  return `<h1>Twin Isle</h1><p>${hint}</p>`
}

/** How the names of the players are looked up. */
type Named = Parameters<typeof nameOf>[0]

export const refusalText = ({ color }: Refused) =>
  color ? `${colorNames[color]} is taken. Use another Piece` : 'This Piece is not in the game. Use another Piece'

export function cornerMarkup(named: Named, seat: Seat, isSeated: boolean) {
  const name = nameOf(named, seat)
  return isSeated
    ? `<h2>${pawn(seat)}${name}</h2><p>Tap to leave</p>`
    : `${pawn(seat)}<h2>${name}</h2><p>Tap to sit</p>`
}

/** `none`: this seat has no Piece. `here` and `away` tell where its own Piece is. */
export type PieceState = 'none' | 'here' | 'away'

/** The same corner when players pick with Pieces. It has no name before it has a color. */
export function pieceCornerMarkup(named: Named, seat: Seat, { isSeated, piece, refusal }: { isSeated: boolean; piece: PieceState; refusal?: string }) {
  const news = refusal ? `<strong class="refused">${refusal}</strong>`
    : piece !== 'none' ? '<strong class="ready">Your Piece is ready</strong>'
      : isSeated ? '<strong class="ready">You pick with a finger</strong>' : '<strong>Put your Piece in the ring</strong>'
  const words = !isSeated ? '<p>No Piece? Tap to sit</p>' : piece === 'here' ? '' : '<p>Tap to leave</p>'
  return `${isSeated ? `<h2>${pawn(seat)}${nameOf(named, seat)}</h2>` : pawn(seat)}${news}${words}`
}

export const soundMarkup = (isMuted: boolean) =>
  `<svg viewBox="0 0 32 32" aria-hidden="true"><use href="#${isMuted ? 'silent' : 'loud'}"/></svg>`

export type Choice = { readonly name: 'fingers' | 'pieces' | 'five' | 'seven' | 'centered' | 'complete'; readonly markup: string; readonly isChosen: boolean; readonly isOpen: boolean }

export function choicesOf(setup: Setup): readonly Choice[] {
  const { size, bonuses, pickWith } = setup
  const isLargeOpen = allowsLargeIslands(setup)
  const bonus = (label: string, points: number) => `<span class="mark"></span>${label}<b>+${points}</b>`
  return [
    { name: 'fingers', markup: '<span class="mark round"></span>Fingers', isChosen: pickWith === 'fingers', isOpen: true },
    { name: 'pieces', markup: '<span class="mark round"></span><span>Arcade Pieces</span>', isChosen: pickWith === 'pieces', isOpen: true },
    { name: 'five', markup: '<span class="mark round"></span>5×5', isChosen: size === 5, isOpen: true },
    {
      name: 'seven', isChosen: size === 7, isOpen: isLargeOpen,
      markup: `<span class="mark round"></span><span>7×7${isLargeOpen ? '' : '<small>2 players</small>'}</span>`,
    },
    { name: 'centered', markup: bonus('Centered home', 10), isChosen: bonuses.centered, isOpen: true },
    { name: 'complete', markup: bonus('Complete island', 5), isChosen: bonuses.complete, isOpen: true },
  ]
}

function roundOf({ players, deck, next }: Match) {
  const isShort = players.length === 2 && players[0]?.island.size === 5
  const total = isShort ? 6 : 12
  return { round: total - deck.length / 4 - (next.length > 0 ? 1 : 0), total }
}

const listOf = (names: readonly string[]) =>
  names.length > 1 ? `${names.slice(0, -1).join(', ')} and ${names.at(-1)}` : names.join('')

export function verdictMarkup(named: Named, match: Match, bonuses: Setup['bonuses']) {
  const names = result(match, bonuses).winners.map(seat => nameOf(named, seat))
  return names.length > 1 ? `<p>Shared win</p><small>${listOf(names)}</small>` : `<p>${listOf(names)} wins</p>`
}

export function stripMarkup(match: Match, turn: TurnGuide) {
  const { round, total } = roundOf(match)
  const { placing = [] } = turn
  if (placing.length > 1) {
    return `<div class="banner shared"><p>${turn.title}<b>${turn.action}</b><span>Still to place ${placing.map(seat => pawn(seat)).join('')}</span></p></div>
    <p class="round">Round ${round}<br>of ${total}</p>`
  }
  const line = turn.hint ?? (turn.then.length > 0 ? `Then ${turn.then.map(seat => pawn(seat)).join('')}` : '')
  return `<div class="banner" data-seat="${turn.seat}"><i>${pawn(turn.seat)}</i><p>${turn.title}<b>${turn.action}</b><span>${line}</span></p></div>
    <p class="round">Round ${round}<br>of ${total}</p>`
}

export function noteMarkup(match: Match, pickWith: Setup['pickWith']) {
  const note = roundNote(match, pickWith)
  return note ? `<h2>${note.title}</h2><p>${note.text}</p>` : ''
}

export function resultMarkup(named: Named, match: Match, { centered, complete }: Setup['bonuses']) {
  const { scores, winners } = result(match, { centered, complete })
  const points = (earned: number) => `<td>${earned > 0 ? `+${earned}` : '–'}</td>`
  const heading = centered || complete
    ? `<tr class="headings"><td></td><td></td><th>Island</th>${centered ? '<th>Home</th>' : ''}${complete ? '<th>Full</th>' : ''}<th>Total</th></tr>` : ''
  const row = (earned: PlayerScore) =>
    `<tr class="${winners.includes(earned.seat) ? 'winner' : ''}">
      <td>${pawn(earned.seat)}</td><th scope="row">${nameOf(named, earned.seat)}</th>
      ${heading && `<td>${earned.land}</td>`}${centered ? points(earned.centered) : ''}${complete ? points(earned.complete) : ''}
      <td class="score">${earned.score}</td>
    </tr>`
  return `<table>${heading}${scores.map(row).join('')}</table>`
}

export function finalTrayMarkup(named: Named, match: Match, bonuses: Setup['bonuses'], { seat, isPieceLeft }: { seat: Seat; isPieceLeft: boolean }) {
  const { scores, winners } = result(match, bonuses)
  const total = scores.find(earned => earned.seat === seat)?.score
  return `<header>${pawn(seat)}<h2>${nameOf(named, seat)}</h2></header>
    <div class="well final"><output aria-label="Final score">${total}</output><p>${winners.includes(seat) ? 'Winner' : 'points'}</p>${isPieceLeft ? '<p>Take your Piece off the row</p>' : ''}</div>`
}
