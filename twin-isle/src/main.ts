import './style.css'
import { Board } from '@board.fun/web-sdk'
import { cancelAll, createApp, nextAlarm } from './app.ts'
import { loadArt } from './art.ts'
import type { Change } from './changes.ts'
import { fromBoard, fromPointer, piecesOn, type Contact } from './contacts.ts'
import { fixtures } from './fixtures.ts'
import { playFrame } from './frame.ts'
import { table } from './layout.ts'
import type { Piece } from './pieces.ts'
import { createSound } from './sound.ts'
import { createView } from './view.ts'

const root = document.querySelector('main')!

function openingApp() {
  const name = new URLSearchParams(location.search).get('fixture')
  if (name === null) return createApp()
  const scene = fixtures[name]
  if (!scene) throw new Error(`No fixture ${name}. Try ${Object.keys(fixtures).join(', ')}`)
  return createApp(scene.match, scene.plan)
}

let app = cancelAll(openingApp(), performance.now())
let paused = false
const render = createView(root)
const sound = createSound()

let alarm: ReturnType<typeof setTimeout> | undefined
let alarmAt: number | undefined

/** Contacts can stop coming while nothing on the table moves, so a turn that ends by itself needs its own clock. */
function setAlarm() {
  const at = paused ? undefined : nextAlarm(app, performance.now())
  if (at === alarmAt) return
  clearTimeout(alarm)
  alarmAt = at
  if (at !== undefined) alarm = setTimeout(() => {
    alarmAt = undefined
    handle([])
  }, at - performance.now())
}

function show(changes: readonly Change[]) {
  setAlarm()
  sound.mute(app.isMuted)
  sound.play(changes)
  render(app, changes)
}

function handle(contacts: readonly Contact[], found?: readonly Piece[]) {
  if (paused) return
  if (contacts.some(({ phase }) => phase === 'down' || phase === 'up')) sound.wake()
  const next = playFrame(app, { contacts, found }, { now: performance.now(), random: Math.random })
  app = next.app
  show(next.changes)
}

function dropTouches() {
  app = cancelAll(app, performance.now())
  show([])
}

function fitTable() {
  root.style.scale = String(Math.min(innerWidth / table.width, innerHeight / table.height))
}

if (Board.isOnDevice) {
  Board.pause.setContext({ gameName: 'Twin Isle', offerSaveOption: false })
  Board.pause.onResult(({ action }) => {
    if (action === 'quit') Board.application.quit()
  })
  Board.application.onPause(() => {
    paused = true
    sound.rest()
    dropTouches()
  })
  Board.application.onResume(() => {
    paused = false
    dropTouches()
    sound.wake()
  })
}

function listen() {
  if (Board.isOnDevice) {
    Board.input.subscribe(contacts => handle(fromBoard(contacts), piecesOn(contacts)))
    return
  }
  function onPointer(event: PointerEvent) {
    if (event.type === 'pointerdown') root.setPointerCapture(event.pointerId)
    const contact = fromPointer(event, root.getBoundingClientRect())
    if (contact) handle([contact])
  }
  root.onpointerdown = root.onpointermove = root.onpointerup = root.onpointercancel = onPointer
  window.addEventListener('blur', dropTouches)
}
// On Board, contacts come from the SDK, and only a page event may count as the touch that unlocks audio.
window.addEventListener('pointerup', () => { if (!paused) sound.wake() })
root.addEventListener('contextmenu', event => event.preventDefault())
window.addEventListener('resize', fitTable)
fitTable()

// The table stays dark until its pictures are in memory, so no square is ever empty. The settings button works from the start.
root.hidden = true
void loadArt().then(() => {
  root.hidden = false
  listen()
  show([])
})
