import '@fontsource/fredoka/latin-700.css'
import '@fontsource-variable/nunito'
import './style.css'
import { connectBoard } from './board.ts'
import { Game } from './game.ts'

const cards = document.querySelector('#cards')!
const dialog = document.querySelector('dialog')!
const confirm = document.querySelector<HTMLButtonElement>('#confirm')!
const cancel = document.querySelector<HTMLButtonElement>('#cancel')!
const settings = document.querySelector<HTMLButtonElement>('#settings')!
const delays = document.querySelector<HTMLElement>('#delays')!
const delayButtons = delays.querySelectorAll('button')
const solo = document.querySelector('#solo')!
const duo = document.querySelector('#duo')!
const left = document.querySelector('#left')!
const right = document.querySelector('#right')!
const status = document.querySelector('#status')!
const logo = document.querySelector<HTMLElement>('#logo')!
const greeting = document.querySelector<HTMLElement>('#greeting')!
const corners = new Set<number>()
let greetingTimer: number | undefined
let game: Game
let paused = false
let timer: number | undefined
let flipDelay = 1000

try {
  const saved = localStorage.getItem('flipDelay')
  if (Array.from(delayButtons).some(button => button.value === saved)) flipDelay = Number(saved)
} catch {
  flipDelay = 1000
}

function updateDelayButtons() {
  for (const button of delayButtons) {
    button.setAttribute('aria-pressed', String(Number(button.value) === flipDelay))
  }
}

for (const button of delayButtons) {
  button.onclick = () => {
    flipDelay = Number(button.value)
    updateDelayButtons()
    try {
      localStorage.setItem('flipDelay', button.value)
    } catch {
      return
    }
  }
}

function show(title: string, message: string, label: string, action?: () => void) {
  document.querySelector('#title')!.textContent = title
  document.querySelector('#message')!.textContent = message
  confirm.textContent = label
  cancel.hidden = !action || game.complete
  confirm.onclick = () => {
    dialog.close()
    action?.()
  }
  clearTimeout(timer)
  dialog.showModal()
}

function finish() {
  const [a, b] = game.scores
  const title = game.players === 1 ? 'Reef complete!'
    : a === b ? 'It’s a tie!' : `Player ${a > b ? 1 : 2} wins!`
  const result = game.players === 1 ? `All 10 pairs in ${game.moves} moves.` : `Player 1: ${a}   ·   Player 2: ${b}`
  show(title, result, 'Play again', () => start(game.players))
}

function schedule() {
  clearTimeout(timer)
  if (paused || dialog.open) return
  if (game.complete) timer = window.setTimeout(finish, 750)
  else if (game.open.length === 2) {
    timer = window.setTimeout(() => {
      game.hideMiss()
      render()
    }, flipDelay)
  }
}

function render() {
  const single = game.players === 1
  settings.disabled = game.complete
  document.querySelector<HTMLButtonElement>('#help')!.disabled = game.complete
  solo.setAttribute('aria-pressed', String(single))
  duo.setAttribute('aria-pressed', String(!single))
  document.querySelector('#left-label')!.textContent = single ? 'Pairs' : 'Player 1'
  document.querySelector('#right-label')!.textContent = single ? 'Moves' : 'Player 2'
  left.textContent = single ? `${game.scores[0]} / 10` : String(game.scores[0])
  right.textContent = String(single ? game.moves : game.scores[1])
  left.parentElement!.classList.toggle('turn', !single && game.turn === 0)
  right.parentElement!.classList.toggle('turn', !single && game.turn === 1)
  for (const [index, card] of Array.from(cards.children).entries()) {
    const found = game.matched.has(index)
    const visible = found || game.open.includes(index)
    card.classList.toggle('up', visible)
    card.classList.toggle('found', found)
    card.setAttribute('aria-disabled', String(visible || game.open.length === 2))
    card.setAttribute('aria-label', `Card ${index + 1}: ${visible ? game.cards[index] : 'hidden'}${found ? ', matched' : ''}`)
  }
}

function restoreLogo() {
  logo.hidden = false
  greeting.hidden = true
}

function checkCorner(index: number) {
  if (corners.size === 4) return
  const columns = getComputedStyle(cards).gridTemplateColumns.split(' ').length
  const count = game.cards.length
  const corner = [0, columns - 1, count - columns, count - 1].indexOf(index)
  if (corner === -1) return
  corners.add(corner)
  if (corners.size === 4) {
    logo.hidden = true
    greeting.hidden = false
    greetingTimer = window.setTimeout(restoreLogo, 3000)
  }
}

function flip(index: number) {
  if (paused || dialog.open) return
  checkCorner(index)
  if (!game.flip(index)) return
  const outcome = game.open.length === 2 ? 'No match.' : game.open.length === 0 ? 'Match!' : ''
  status.textContent = `${game.cards[index]}. ${outcome}`
  render()
  schedule()
}

function start(players: 1 | 2) {
  clearTimeout(timer)
  clearTimeout(greetingTimer)
  restoreLogo()
  corners.clear()
  game = new Game(players)
  status.textContent = 'New game. Find all 10 pairs.'
  cards.replaceChildren(...game.cards.map((animal, index) => {
    const card = document.createElement('button')
    card.className = 'card'
    card.innerHTML = `<span class="back"></span><span class="face"><svg viewBox="0 0 120 120" aria-hidden="true"><use href="./animals.svg#${animal}"/></svg></span>`
    card.onclick = () => flip(index)
    return card
  }))
  render()
}

function restart(players: 1 | 2) {
  if (!game.complete && (game.moves || game.open.length)) {
    show('Start over?', 'Your current game will be lost.', 'New game', () => start(players))
  } else start(players)
}

solo.addEventListener('click', () => { if (game.players !== 1) restart(1) })
duo.addEventListener('click', () => { if (game.players !== 2) restart(2) })
document.querySelector('#new')!.addEventListener('click', () => restart(game.players))
settings.onclick = () => {
  updateDelayButtons()
  delays.hidden = false
  show('Settings', 'How long should mismatched cards stay face up?', 'Done')
}
document.querySelector('#help')!.addEventListener('click', () => {
  show('How to play', [
    'Flip two shells to find matching sea creatures. Find all 10 pairs in as few moves as you can.',
    'On Board, tap or slide a Piece to a shell and lift it to reveal the card.',
    'Two players: the highlighted player goes next. Match to play again. Miss and pass the turn. Most pairs wins!',
  ].join('\n\n'), 'Got it')
})
cancel.onclick = () => dialog.close()
dialog.onclose = () => {
  if (dialog.open) return
  delays.hidden = true
  if (!game.complete) schedule()
}
start(1)
connectBoard(value => {
  paused = value
  schedule()
})
