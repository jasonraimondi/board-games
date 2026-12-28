import { clamp, type Input } from './game.ts'

export const pads = { move: 175, aim: 470, jump: 676, fire: 844 }
export type Contact = {
  x: number; y: number; angle?: number
  finger?: number; phase?: 'down' | 'up' | 'cancel'
}

export function controls(contacts: readonly Contact[], side: number, arc: boolean) {
  const local = contacts.map(c => ({ ...c, x: c.x - side * 960 }))
    .filter(c => c.x >= 0 && c.x < 960 && c.y >= 800)
  const pieces = local.filter(c => c.finger === undefined && !c.phase)
  const move = pieces.find(c => Math.abs(c.x - pads.move) <= 145)
  const aim = pieces.find(c => Math.abs(c.x - pads.aim) <= 130)
  const taps = local.filter(c => c.finger !== undefined && c.phase === 'down')
  const button = (c: Contact, x: number) => Math.hypot(c.x - x, c.y - 943) < 75
  const fire = local.find(c => c.finger !== undefined && button(c, pads.fire))
  const toggle = taps.some(c => Math.abs(c.x - pads.aim) < 120 && c.y > 1010)
  const input: Input = {}
  if (!local.some(c => c.phase === 'cancel')) {
    const offset = move ? move.x - pads.move : 0
    input.walk = Math.abs(offset) < 34 ? 0 : Math.sign(offset)
    if (aim) {
      input.angle = arc ? clamp(90 - (aim.x - pads.aim) * .8, 0, 180)
        : clamp(aim.angle ?? 90, 0, 180)
    }
    input.jump = taps.some(c => button(c, pads.jump))
    if (fire) input.fire = fire.phase === 'down' ? 'press' : fire.phase === 'up' ? 'release' : 'hold'
  }
  return { input, move, aim, toggle, finger: fire?.finger }
}
