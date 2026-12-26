import { Board, BoardContactType as Type, BoardContactPhase as Phase } from '@board.fun/web-sdk'
import { clamp, dt, start, step, type Input } from './game.ts'
import { controls, pads, type Contact } from './controls.ts'
import { draw } from './draw.ts'

const canvas = document.querySelector('canvas')!
const ctx = canvas.getContext('2d')!
let match = start()
let input: Input = {}
let armed: number | undefined
let paused = false
let lastFrame = 0
let contacts: Contact[] = []
const arc = [!Board.isOnDevice, !Board.isOnDevice]
const pointers = new Map<number, Contact>()
const virtual = [0, 960].flatMap(x => [
  { x: x + pads.move, y: 940 }, { x: x + pads.aim + (x ? -56 : 56), y: 940 },
])

function resetInput() {
  input = {}
  armed = undefined
  match.charge = 0
  pointers.clear()
  virtual[0].x = pads.move
  virtual[2].x = pads.move + 960
  contacts = Board.isOnDevice ? [] : virtual
}

function receive(frame: Contact[]) {
  if (paused) return
  lastFrame = performance.now()
  contacts = frame
  if (match.result) {
    if (frame.some(c => c.finger !== undefined && c.phase === 'down' &&
      Math.abs(c.x - 960) < 180 && Math.abs(c.y - 475) < 54)) {
      match = start()
      arc.fill(!Board.isOnDevice)
      virtual[1].x = pads.aim + 56
      virtual[3].x = 960 + pads.aim - 56
      resetInput()
    }
    return
  }
  if (match.core || match.settling || input.fire === 'release') return
  const side = match.active % 2
  const state = controls(frame, side, arc[side])
  if (Board.isOnDevice && state.toggle && !match.charge) arc[side] = !arc[side]
  const next = state.input
  if (next.fire === 'press' && armed === undefined) armed = state.finger
  if (!next.fire || state.finger !== armed) {
    armed = undefined
    match.charge = 0
    next.fire = undefined
  }
  if (next.fire === 'hold' && input.fire === 'press') next.fire = 'press'
  if (next.walk !== undefined && input.jump) next.jump = true
  input = next
}

if (Board.isOnDevice) {
  Board.pause.setContext({ gameName: 'Scrap Salvo', offerSaveOption: false })
  Board.pause.onResult(({ action }) => {
    if (action === 'quit') Board.application.quit()
  })
  Board.application.onPause(() => { paused = true; resetInput() })
  Board.application.onResume(() => { paused = false; resetInput() })
  Board.input.subscribe(frame => {
    if (performance.now() - lastFrame > 150) resetInput()
    receive(frame.filter(c => c.type === Type.Glyph || c.type === Type.Finger).map(c => ({
      x: c.x, y: c.y,
      angle: Math.abs(((c.orientation + 540) % 360) - 180),
      finger: c.type === Type.Finger ? c.contactId : undefined,
      phase: c.phase === Phase.Canceled ? 'cancel' : c.phase === Phase.Ended ? 'up'
        : c.type === Type.Finger && c.phase === Phase.Began ? 'down' : undefined,
    })))
  })
} else {
  resetInput()
  function pointer(e: PointerEvent) {
    const rect = canvas.getBoundingClientRect()
    const x = (e.clientX - rect.left) * 1920 / rect.width
    const y = (e.clientY - rect.top) * 1080 / rect.height
    const id = e.pointerId
    const base = match.active % 2 * 960
    if (e.type === 'pointerdown') {
      if (!match.result && (x < base || x >= base + 960 || y < 800 || match.core || match.settling)) return
      canvas.setPointerCapture(id)
      pointers.set(id, { x, y, finger: id, phase: 'down' })
    }
    const c = pointers.get(id)
    if (!c) return
    const up = e.type === 'pointerup'
    if (c.y >= 800 && c.x >= base && c.x < base + 610 && !match.result) {
      const move = c.x < base + 320
      const piece = virtual[match.active % 2 * 2 + (move ? 0 : 1)]
      const center = base + (move ? pads.move : pads.aim)
      piece.x = up && move ? center : clamp(x, center - 120, center + 120)
      receive([...virtual, ...Array.from(pointers.values()).filter(p => p !== c)])
    } else {
      Object.assign(c, { x, y, phase: up ? 'up' : e.type === 'pointerdown' ? 'down' : undefined })
      receive([...virtual, ...pointers.values()])
    }
    c.phase = undefined
    if (up) pointers.delete(id)
  }
  canvas.onpointerdown = canvas.onpointermove = canvas.onpointerup = pointer
  canvas.onpointercancel = resetInput
}
window.addEventListener('blur', resetInput)
document.addEventListener('visibilitychange', resetInput)

let previous = performance.now()
let elapsed = 0
function tick(now: number) {
  if (Board.isOnDevice && now - lastFrame > 150) resetInput()
  if (!paused) elapsed += Math.min(.05, (now - previous) / 1000)
  previous = now
  while (elapsed >= dt) {
    const active = match.active
    step(match, input)
    input.jump = false
    if (input.fire === 'press') input.fire = 'hold'
    if (input.fire === 'release' || active !== match.active) resetInput()
    elapsed -= dt
  }
  draw(ctx, match, contacts, arc, Board.isOnDevice)
  requestAnimationFrame(tick)
}
requestAnimationFrame(tick)
