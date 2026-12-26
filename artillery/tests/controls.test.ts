import test from 'node:test'
import assert from 'node:assert/strict'
import { controls, type Contact } from '../src/controls.ts'
import { start, step } from '../src/game.ts'

const move = { x: 175, y: 930 }
const aim = { x: 470, y: 930, angle: 55 }
const fire = { x: 844, y: 940, finger: 0 }
const frame = (contacts: Contact[]) => controls(contacts, 0, false).input

test('four Pieces, centered Move and inactive fingers', () => {
  const input = frame([move, aim, { ...move, x: 1060 }, { ...aim, x: 1410 },
    { ...fire, x: 1804, phase: 'down' }])
  assert.deepEqual(input, { walk: 0, angle: 55, jump: false })
  assert.equal(controls([move, { ...aim, x: 370 }], 0, true).input.angle, 170)
})

test('a missing Piece, lost finger or canceled touch disarms until a fresh press', () => {
  for (const contacts of [[aim, fire], [move, fire], [move, aim], [move, aim, { ...fire, phase: 'cancel' }]] satisfies Contact[][]) {
    const m = start()
    step(m, frame([move, aim, { ...fire, phase: 'down' }]))
    assert.ok(m.charge)
    step(m, frame(contacts))
    step(m, frame([move, aim, fire]))
    step(m, frame([move, aim, { ...fire, phase: 'up' }]))
    assert.equal(m.core, null)
    assert.equal(m.charge, 0)
  }
})
