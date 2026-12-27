import '@fontsource-variable/grenze-gotisch'
import '@fontsource/grenze/latin-500.css'
import '@fontsource/grenze/latin-700.css'
import './style.css'
import { connectBoard } from './board.ts'
import { Checkers } from './checkers.ts'
import { Chess } from './chess.ts'
import { columnOf, isDark, rowOf, type Match, type Move, type Side } from './match.ts'
import { createStatues, drawPiece } from './statues.ts'

const find = <T extends HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const board = find('#board')
const dialog = find<HTMLDialogElement>('dialog')
const confirm = find<HTMLButtonElement>('#confirm')
const cancel = find<HTMLButtonElement>('#cancel')
const promotions = find('#promotions')
const status = find('#status')
const armies = [find('.army.marble'), find('.army.obsidian')]
const statues = createStatues(board, find('#pieces'))

const names = ['Marble', 'Obsidian'] as const
const games = { chess: () => Chess.fromFen(), checkers: () => Checkers.start() }
type Mode = keyof typeof games
const modes: readonly Mode[] = ['chess', 'checkers']

let mode: Mode = 'chess'
let opening: Match
let match: Match
let selected: number | undefined
let busy = false
let paused = false

const squares = Array.from({ length: 64 }, (_, index) => {
  const square = document.createElement('button')
  square.className = `square ${isDark(index) ? 'dark' : 'light'}`
  square.onclick = () => choose(index)
  return square
})
find('#squares').append(...squares)

const mustCapture = () => mode === 'checkers' && match.moves[0]?.taken !== undefined

function describe(side: Side) {
  const { result, turn, check } = match
  if (result) return result.winner === undefined ? 'Draw' : result.winner === side ? 'Victorious' : 'Defeated'
  if (turn !== side) return 'Waiting'
  if (check !== undefined) return 'In check!'
  return mustCapture() ? 'Must capture' : 'Your move'
}

function render() {
  const targets = match.moves.filter(move => move.from === selected)
  for (const [index, square] of squares.entries()) {
    const piece = match.cells[index]
    const target = targets.find(move => move.to === index)
    const name = `${'abcdefgh'[columnOf(index)]}${8 - rowOf(index)}`
    square.classList.toggle('selected', index === selected)
    square.classList.toggle('move', target !== undefined && target.taken === undefined)
    square.classList.toggle('capture', target?.taken !== undefined)
    square.classList.toggle('check', index === match.check)
    square.classList.toggle('ready', selected === undefined && mustCapture() && match.moves.some(move => move.from === index))
    square.setAttribute('aria-label', [
      name, piece ? `${names[piece.side]} ${piece.kind}` : 'empty', target && (target.taken === undefined ? 'can move here' : 'can capture here'),
    ].filter(Boolean).join(', '))
    square.setAttribute('aria-pressed', String(index === selected))
  }
  const standing = new Set(match.cells.map(piece => piece?.id))
  for (const side of [0, 1] as const) {
    armies[side].classList.toggle('turn', !match.result && match.turn === side)
    armies[side].querySelector('.state')!.textContent = describe(side)
    armies[side].querySelector('.fallen')!.replaceChildren(...opening.cells.flatMap(piece =>
      piece?.side === side && !standing.has(piece.id) ? drawPiece(piece) : []))
  }
  for (const name of modes) find(`#${name}`).setAttribute('aria-pressed', String(name === mode))
}

function choose(index: number) {
  if (busy || paused || match.result) return
  const options = match.moves.filter(move => move.from === selected && move.to === index)
  if (options.length > 1) return askPromotion(options)
  if (options.length === 1) return void perform(options[0])
  selected = index !== selected && match.moves.some(move => move.from === index) ? index : undefined
  render()
}

async function perform(move: Move) {
  busy = true
  selected = undefined
  render()
  const mover = match.turn
  await statues.move(match, move)
  match = match.play(move)
  statues.show(match)
  if (match.turn === mover) selected = move.to
  busy = false
  render()
  status.textContent = match.result
    ? `${match.result.reason}.` : `${names[match.turn]}: ${describe(match.turn)}`
  if (match.result) finish()
}

function show(title: string, message: string, label?: string, action?: () => void, dismiss?: string) {
  find('#title').textContent = title
  find('#message').textContent = message
  promotions.replaceChildren()
  confirm.hidden = !label
  confirm.textContent = label ?? ''
  confirm.onclick = () => {
    dialog.close()
    action?.()
  }
  cancel.hidden = !dismiss
  cancel.textContent = dismiss ?? ''
  dialog.showModal()
}

function askPromotion(options: Move[]) {
  show('Awaken a new statue', 'Your pawn crossed the hall. What does it become?', undefined, undefined, 'Not yet')
  promotions.append(...options.map(move => {
    const button = document.createElement('button')
    button.setAttribute('aria-label', move.promote!)
    button.append(drawPiece({ side: match.turn, kind: move.promote! }))
    button.onclick = () => {
      dialog.close()
      void perform(move)
    }
    return button
  }))
}

function finish() {
  const { winner, reason } = match.result!
  show(winner === undefined ? 'A draw' : `${names[winner]} wins!`, `${reason}.`, 'Play again', () => start(mode), 'View board')
}

function start(next: Mode) {
  mode = next
  opening = match = games[mode]()
  selected = undefined
  statues.show(match)
  render()
  status.textContent = `New game of ${mode}. ${names[match.turn]} moves first.`
}

function restart(next: Mode) {
  if (busy) return
  if (match === opening || match.result) start(next)
  else show('Start over?', 'The current battle will be lost.', 'New game', () => start(next), 'Keep playing')
}

for (const name of modes) find(`#${name}`).onclick = () => { if (name !== mode) restart(name) }
find('#new').onclick = () => restart(mode)
find('#help').onclick = () => show('How to play', [
  'Tap a statue, then a glowing square. On Board you can also lift a Piece from each square instead of tapping.',
  mode === 'chess'
    ? 'Marble moves first. Trap the enemy king to win. To castle, move the king two squares toward a rook. The game is drawn after three repeats of a position, or fifty moves each without a capture or pawn move.'
    : 'Obsidian moves first. Stones move diagonally forward and smash enemies by jumping them. You must capture when you can, and keep jumping while the same stone has another capture. Reach the far row to be crowned and move both ways. Leave your opponent with no moves to win.',
].join('\n\n'), 'Got it')
cancel.onclick = () => dialog.close()

start('chess')
connectBoard(value => { paused = value })
