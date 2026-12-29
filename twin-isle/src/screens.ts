import { roundNote, seatNames, type TurnGuide } from './guide.ts'
import { result, type PlayerScore } from './match.ts'
import { allowsLargeIslands, canStart, type Setup } from './setup.ts'
import type { Match, Seat } from './types.ts'

export const pawn = (seat: Seat, state = '') =>
  `<svg class="pawn ${state}" data-seat="${seat}" viewBox="0 0 56 56" aria-hidden="true"><use href="#pawn-${seat}"/></svg>`

export function titleMarkup(setup: Setup) {
  const hint = canStart(setup) ? `${setup.seats.length} players` : 'Tap 2 to 4 corners to sit'
  return `<h1>Twin Isle</h1><p>${hint}</p>`
}

export type PieceState = 'none' | 'ready' | 'here' | 'taken'

export function cornerMarkup(seat: Seat, isSeated: boolean, piece?: PieceState) {
  const ask = piece === 'taken' ? 'This Piece is taken. Use another one' : 'Put your Piece in the ring'
  const words = piece === 'here' ? '' : `<p>${isSeated ? 'Tap to leave' : 'Tap to sit'}</p>`
  const news = piece === undefined ? '' : `<strong class="${piece}">${piece === 'none' || piece === 'taken' ? ask : 'Your Piece is ready'}</strong>`
  return isSeated
    ? `<h2>${pawn(seat)}${seatNames[seat]}</h2>${news}${words}`
    : `${pawn(seat)}<h2>${seatNames[seat]}</h2>${news}${words}`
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

export function stripMarkup(match: Match, bonuses: Setup['bonuses'], turn: TurnGuide | undefined) {
  if (!turn) {
    const names = result(match, bonuses).winners.map(seat => seatNames[seat])
    return names.length > 1
      ? `<p class="verdict">Shared win</p><small>${listOf(names)}</small>` : `<p class="verdict">${listOf(names)} wins</p>`
  }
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

export function noteMarkup(match: Match) {
  const note = roundNote(match)
  return note ? `<h2>${note.title}</h2><p>${note.text}</p>` : ''
}

export function resultMarkup(match: Match, { centered, complete }: Setup['bonuses']) {
  const { scores, winners } = result(match, { centered, complete })
  const points = (earned: number) => `<td>${earned > 0 ? `+${earned}` : '–'}</td>`
  const heading = centered || complete
    ? `<tr class="headings"><td></td><td></td><th>Island</th>${centered ? '<th>Home</th>' : ''}${complete ? '<th>Full</th>' : ''}<th>Total</th></tr>` : ''
  const row = (earned: PlayerScore) =>
    `<tr class="${winners.includes(earned.seat) ? 'winner' : ''}">
      <td>${pawn(earned.seat)}</td><th scope="row">${seatNames[earned.seat]}</th>
      ${heading && `<td>${earned.land}</td>`}${centered ? points(earned.centered) : ''}${complete ? points(earned.complete) : ''}
      <td class="score">${earned.score}</td>
    </tr>`
  return `<table>${heading}${scores.map(row).join('')}</table>`
}

export function finalTrayMarkup(match: Match, bonuses: Setup['bonuses'], seat: Seat) {
  const { scores, winners } = result(match, bonuses)
  const total = scores.find(earned => earned.seat === seat)?.score
  return `<header>${pawn(seat)}<h2>${seatNames[seat]}</h2></header>
    <div class="well final"><output aria-label="Final score">${total}</output><p>${winners.includes(seat) ? 'Winner' : 'points'}</p></div>`
}
