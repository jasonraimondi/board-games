import test from 'node:test'
import assert from 'node:assert/strict'
import { start, step, camera, explode } from '../src/game.ts'

test('walk budget and camera limits', () => {
  const m = start()
  assert.equal(camera(m), 0)
  for (let i = 0; i < 600; i++) step(m, { walk: 1 })
  assert.equal(m.fighters[0].x, 500)
  assert.equal(m.travel, 0)
  m.active = 1
  assert.equal(camera(m), 384)
})

function settle(m: ReturnType<typeof start>) {
  for (let i = 0; i < 650 && (m.core || m.settling) && !m.result; i++) step(m, {})
  assert.ok(m.result || (!m.core && !m.settling))
}

test('only one jump per turn, even after landing', () => {
  const m = start()
  const f = m.fighters[0]
  const y = f.y
  step(m, { jump: true })
  assert.ok(f.y < y)
  for (let i = 0; i < 150; i++) step(m, {})
  step(m, { jump: true })
  assert.equal(f.y, y)
})

test('charging locks walk and aim, caps power and produces a repeatable shot', () => {
  function shoot() {
    const m = start()
    step(m, { angle: 45, fire: 'press' })
    for (let i = 0; i < 300; i++) step(m, { walk: -1, angle: 0, fire: 'hold' })
    assert.equal(m.charge, 1)
    assert.equal(m.fighters[0].x, 280)
    assert.equal(m.fighters[0].angle, 45)
    step(m, { fire: 'release' })
    for (let i = 0; i < 120; i++) step(m, { fire: 'press' })
    assert.ok(m.core && m.core.x > 1300 && m.core.y < 100)
    const point = { ...m.core }
    settle(m)
    assert.equal(m.active, 1)
    return point
  }
  assert.deepEqual(shoot(), shoot())
})

test('a later core falls through the old surface and hits the crater floor', () => {
  const m = start()
  const x = 820, y = m.ground[x]
  explode(m, x, y)
  settle(m)
  m.core = { x, y, vx: 0, vy: 120 }
  step(m, {})
  assert.ok(m.core)
  settle(m)
  assert.ok(m.ground[x] > y + 190)
})

test('friendly blast, push and falloff; casualties do not break squad rotation', () => {
  const m = start()
  const [a, b, ally] = m.fighters
  ally.x = a.x + 100
  ally.y = a.y
  explode(m, a.x, a.y)
  assert.equal(a.hp, 50)
  assert.ok(ally.hp > 50 && ally.hp < 100 && ally.vx > 0)
  assert.equal(b.hp, 100)
  settle(m)
  assert.equal(m.active, 1)
  explode(m, a.x, a.y)
  settle(m)
  assert.equal(a.hp, 0)
  assert.equal(m.active, 2)
  for (const expected of [3, 2, 1]) {
    explode(m, 1152, 200)
    settle(m)
    assert.equal(m.active, expected)
  }
})

test('a complete match of vertical shots ends on the last Mint casualty', () => {
  const m = start()
  for (const active of [0, 1, 2, 3, 0, 1, 2]) {
    assert.equal(m.result, '')
    assert.equal(m.active, active)
    step(m, { angle: 90, fire: 'press' })
    step(m, { fire: 'release' })
    settle(m)
  }
  assert.equal(m.result, 'Gold wins')
})

test('a fighter must jump to clear a steep crater rim', () => {
  const m = start()
  const f = m.fighters[0]
  explode(m, f.x + 200, m.ground[f.x + 200])
  settle(m)
  m.active = 0
  f.x = 480
  f.y = m.ground[480] - 30
  for (let i = 0; i < 80; i++) step(m, { walk: 1 })
  assert.ok(f.x < 586)
  step(m, { jump: true })
  for (let i = 0; i < 65; i++) step(m, { walk: 1 })
  assert.ok(f.x > 586)
})

test('falls resolve before victory or draw', () => {
  for (const draw of [true, false]) {
    const m = start()
    m.fighters[2].hp = m.fighters[3].hp = 0
    m.ground[280] = 850
    if (draw) m.ground[2024] = 850
    explode(m, 1152, 350)
    step(m, {})
    assert.equal(m.result, '')
    settle(m)
    assert.equal(m.result, draw ? 'Draw' : 'Gold wins')
  }
})
