import test from 'node:test'
import assert from 'node:assert/strict'
import { controls, type Contact } from '../src/controls.ts'
import { session } from '../src/session.ts'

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

test('one Piece can walk, then aim, then leave the pads for a finger shot', () => {
  const s = session(true)
  const f = s.match.fighters[0]
  s.receive([{ ...move, x: 265 }], 0)
  s.tick(8)
  assert.ok(f.x > 280)
  s.receive([aim], 16)
  s.tick(24)
  assert.equal(f.angle, 55)
  s.receive([{ ...fire, phase: 'down' }], 32)
  s.tick(40)
  assert.ok(s.match.charge)
  s.receive([{ ...fire, phase: 'up' }], 48)
  s.tick(56)
  assert.ok(s.match.core)
})

test('Fire works at launch without any Pieces', () => {
  const s = session(true)
  s.receive([{ ...fire, phase: 'down' }], 0)
  s.tick(8)
  s.receive([{ ...fire, phase: 'up' }], 16)
  s.tick(24)
  assert.ok(s.match.core)
})

test('a missing Piece, lost finger or canceled touch disarms until a fresh press', () => {
  for (const contacts of [[aim, fire], [move, fire], [move, aim], [move, aim, { ...fire, phase: 'cancel' }]] satisfies Contact[][]) {
    const s = session(true)
    s.receive([move, aim, { ...fire, phase: 'down' }], 0)
    s.tick(8)
    assert.ok(s.match.charge)
    s.receive(contacts, 16)
    s.tick(24)
    s.receive([move, aim, fire], 32)
    s.tick(40)
    s.receive([move, aim, { ...fire, phase: 'up' }], 48)
    s.tick(56)
    assert.equal(s.match.core, null)
    assert.equal(s.match.charge, 0)
  }
})
