import { start, step, type Input } from './game.ts'
import { controls, pads, type Contact } from './controls.ts'

export function session(device: boolean) {
  let match = start()
  let input: Input = {}
  let released = false
  let armed: { finger: number; move: boolean; aim: boolean } | undefined
  let paused = false
  let lastFrame = 0
  let contacts: Contact[] = []
  const arc = [!device, !device]
  const pointers = new Map<number, Contact>()
  const virtual = [0, 960].flatMap(x => [
    { x: x + pads.move, y: 940 }, { x: x + pads.aim + (x ? -56 : 56), y: 940 },
  ])

  function resetInput() {
    released = false
    input = {}
    armed = undefined
    match.charge = 0
    pointers.clear()
    virtual[0].x = pads.move
    virtual[2].x = pads.move + 960
    contacts = device ? [] : virtual
  }

  function receive(frame: Contact[], now = performance.now()) {
    if (paused) return
    expire(now)
    lastFrame = now
    contacts = frame
    if (match.result) {
      if (frame.some(c => c.finger !== undefined && c.phase === 'down' &&
        Math.abs(c.x - 960) < 180 && Math.abs(c.y - 475) < 54)) {
        match = start()
        arc.fill(!device)
        virtual[1].x = pads.aim + 56
        virtual[3].x = 960 + pads.aim - 56
        resetInput()
      }
      return
    }
    if (match.core || match.settling || released) return
    const side = match.active % 2
    const state = controls(frame, side, arc[side])
    if (device && state.toggle && !match.charge) arc[side] = !arc[side]
    const next = state.input
    if (next.fire === 'press' && state.finger !== undefined && !armed) {
      armed = { finger: state.finger, move: !!state.move, aim: !!state.aim }
    }
    if (!next.fire || !armed || state.finger !== armed.finger ||
      (armed.move && !state.move) || (armed.aim && !state.aim)) {
      armed = undefined
      match.charge = 0
      next.fire = undefined
    }
    released = next.fire === 'release'
    if (next.fire && input.fire === 'press') next.fire = 'press'
    if (next.walk !== undefined && input.jump) next.jump = true
    input = next
  }

  function expire(now: number) {
    if (device && now - lastFrame > 150) resetInput()
  }

  function pause(value: boolean) {
    paused = value
    resetInput()
  }

  function tick(now: number) {
    if (paused) return
    expire(now)
    const active = match.active
    step(match, input)
    input.jump = false
    if (input.fire === 'release' || active !== match.active) resetInput()
    else if (input.fire === 'press') input.fire = released ? 'release' : 'hold'
  }

  resetInput()
  return {
    get match() { return match },
    get contacts() { return contacts },
    arc, virtual, pointers, resetInput, receive, pause, tick,
  }
}
