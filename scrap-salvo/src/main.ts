import { Board, BoardContactType as Type, BoardContactPhase as Phase } from '@board.fun/web-sdk'
import { clamp, dt } from './game.ts'
import { pads } from './controls.ts'
import { session } from './session.ts'
import { draw } from './draw.ts'

const canvas = document.querySelector('canvas')!
const ctx = canvas.getContext('2d')!
const game = session(Board.isOnDevice)
const { pointers, virtual, receive, resetInput } = game

if (Board.isOnDevice) {
  Board.pause.setContext({ gameName: 'Scrap Salvo', offerSaveOption: false })
  Board.pause.onResult(({ action }) => {
    if (action === 'quit') Board.application.quit()
  })
  Board.application.onPause(() => game.pause(true))
  Board.application.onResume(() => game.pause(false))
  Board.input.subscribe(frame => {
    receive(frame.filter(c => c.type === Type.Glyph || c.type === Type.Finger).map(c => ({
      x: c.x, y: c.y,
      angle: Math.abs(((c.orientation + 540) % 360) - 180),
      finger: c.type === Type.Finger ? c.contactId : undefined,
      phase: c.phase === Phase.Canceled ? 'cancel' : c.phase === Phase.Ended ? 'up'
        : c.type === Type.Finger && c.phase === Phase.Began ? 'down' : undefined,
    })))
  })
} else {
  function pointer(e: PointerEvent) {
    const { match } = game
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
  elapsed += Math.min(.05, (now - previous) / 1000)
  previous = now
  while (elapsed >= dt) {
    game.tick(now)
    elapsed -= dt
  }
  draw(ctx, game.match, game.contacts, game.arc, Board.isOnDevice)
  requestAnimationFrame(tick)
}
requestAnimationFrame(tick)
