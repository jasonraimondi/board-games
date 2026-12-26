import test from 'node:test'
import assert from 'node:assert/strict'
import { session } from '../src/session.ts'

const pieces = [{ x: 175, y: 940 }, { x: 470, y: 940, angle: 60 }]
const fire = (phase: 'down' | 'up', finger = 0) => [...pieces, { x: 844, y: 940, finger, phase }]

test('a press and release between ticks still launch exactly one core', () => {
  const s = session(true)
  s.receive(fire('down'), 0)
  s.receive(fire('up'), 1)
  s.tick(9)
  s.tick(18)
  assert.ok(s.match.core)
})

for (const loss of ['silence', 'delayed release', 'pause', 'replacement']) {
  test(loss + ' disarms Fire until a fresh press', () => {
    const s = session(true)
    s.receive(fire('down'), 0)
    s.tick(8)
    assert.ok(s.match.charge)
    if (loss === 'pause') {
      s.pause(true)
      s.receive(fire('down'), 9)
      s.pause(false)
    }
    if (loss === 'silence') {
      s.tick(151)
      assert.equal(s.match.charge, 0)
    }
    const time = loss === 'silence' || loss === 'delayed release' ? 152 : 16
    s.receive(fire('up', loss === 'replacement' ? 1 : 0), time)
    s.tick(time + 1)
    assert.equal(s.match.core, null)
    assert.equal(s.match.charge, 0)
    s.receive(fire('down'), time + 2)
    s.tick(time + 10)
    assert.ok(s.match.charge)
  })
}

test('Replay restores the match, pad positions and aim modes', () => {
  for (const device of [true, false]) {
    const s = session(device)
    const original = structuredClone(s.match)
    const pads = structuredClone(s.virtual)
    s.receive([{ finger: 1, phase: 'down', x: 470, y: 1030 }], 0)
    s.virtual[1].x = 390
    s.match.ground.fill(900)
    for (let i = 0; i < 150; i++) s.tick(i * 9)
    assert.equal(s.match.result, 'Draw')
    s.receive([{ finger: 1, phase: 'down', x: 960, y: 475 }], 1500)
    assert.deepEqual(s.match, original)
    assert.deepEqual(s.virtual, pads)
    assert.deepEqual(s.arc, [!device, !device])
  }
})
