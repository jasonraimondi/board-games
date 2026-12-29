import './style.css'
import { Board } from '@board.fun/web-sdk'
import { advance, cancelAll, createApp, receive } from './app.ts'
import { changesBetween, type Change } from './changes.ts'
import { fromBoard, fromPointer, type Contact } from './contacts.ts'
import { fixtures } from './fixtures.ts'
import { table } from './layout.ts'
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
  const at = paused ? undefined : app.settling?.endsAt
  if (at === alarmAt) return
  clearTimeout(alarm)
  alarmAt = at
  if (at !== undefined) alarm = setTimeout(ring, at - performance.now())
}

function ring() {
  alarmAt = undefined
  const before = app
  app = advance(app, performance.now())
  show(changesBetween(before, app))
}

function show(changes: readonly Change[]) {
  setAlarm()
  sound.mute(app.isMuted)
  sound.play(changes)
  render(app, changes)
}

function handle(contacts: readonly Contact[]) {
  if (paused) return
  const changes: Change[] = []
  for (const contact of contacts) {
    if (contact.phase === 'down' || contact.phase === 'up') sound.wake()
    const before = app
    app = receive(app, contact, { now: performance.now(), random: Math.random })
    changes.push(...changesBetween(before, app))
  }
  show(changes)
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
  Board.input.subscribe(contacts => handle(fromBoard(contacts)))
} else {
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
show([])
