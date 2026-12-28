import './style.css'
import { Board } from '@board.fun/web-sdk'
import { cancelAll, createApp, receive } from './app.ts'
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

let app = openingApp()
let paused = false
const render = createView(root)
const sound = createSound()

function handle(contacts: readonly Contact[]) {
  if (paused) return
  const changes: Change[] = []
  for (const contact of contacts) {
    if (contact.phase === 'down' || contact.phase === 'up') sound.wake()
    const before = app
    app = receive(app, contact, { now: performance.now(), random: Math.random })
    changes.push(...changesBetween(before, app))
  }
  sound.mute(app.isMuted)
  sound.play(changes)
  render(app, changes)
}

function dropTouches() {
  app = cancelAll(app)
  render(app)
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
render(app)
