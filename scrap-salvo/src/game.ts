export const width = 2304
export const floor = 800
export const dt = 1 / 120
const gravity = 900
const budget = 220
export const clamp = (n: number, min: number, max: number) => Math.max(min, Math.min(max, n))

type Body = { x: number; y: number; vx: number; vy: number }
export type Input = {
  walk?: number
  angle?: number
  jump?: boolean
  fire?: 'press' | 'hold' | 'release'
}

export function start() {
  const ground = Array.from({ length: width }, (_, x) => {
    const d = Math.abs(x - width / 2)
    return 638 - Math.max(0, 285 - d * .64) + 9 * Math.cos(d / 54)
  })
  const fighters = [280, 2024, 620, 1684].map((x, i) => ({
    x, y: ground[x] - 30, vx: 0, vy: 0, hp: 100, side: i % 2,
    angle: i % 2 ? 135 : 45,
  }))
  return {
    fighters, ground, active: 0, next: [2, 1], travel: budget, jumped: false, charge: 0,
    core: null as Body | null, settling: false, result: '',
    blast: null as { x: number; y: number; life: number } | null,
  }
}
export type Match = ReturnType<typeof start>

export function camera(m: Match) {
  return clamp((m.core ?? m.fighters[m.active]).x - 960, 0, width - 1920)
}

function surface(m: Match, x: number) {
  const y = m.ground[Math.floor(x)]
  return y < floor ? y : Infinity
}

export function explode(m: Match, x: number, y: number) {
  m.core = null
  m.settling = true
  m.blast = { x, y, life: .35 }
  for (let i = Math.max(0, Math.ceil(x - 106)); i < Math.min(width, x + 106); i++) {
    const depth = Math.sqrt(106 ** 2 - (i - x) ** 2)
    if (m.ground[i] >= y - depth) m.ground[i] = Math.max(m.ground[i], y + depth)
  }
  for (const f of m.fighters) {
    const strength = clamp((185 - Math.hypot(f.x - x, f.y - y)) / 145, 0, 1)
    if (!f.hp || !strength) continue
    f.hp = Math.max(0, f.hp - Math.ceil(50 * strength))
    f.vx = (f.x < x ? -1 : 1) * strength * 245
    f.vy = -300 * strength
  }
}

function advance(m: Match) {
  const alive = m.fighters.filter(f => f.hp)
  if (!alive.length) m.result = 'Draw'
  else if (alive.every(f => f.side === alive[0].side)) m.result = alive[0].side ? 'Gold wins' : 'Mint wins'
  if (m.result) return
  const side = 1 - m.fighters[m.active].side
  const next = m.next[side]
  m.active = m.fighters[next].hp ? next : (next + 2) % 4
  m.next[side] = (m.active + 2) % 4
  m.jumped = m.settling = false
  m.travel = budget
}

export function step(m: Match, input: Input) {
  if (m.result) return
  if (m.blast && (m.blast.life -= dt) <= 0) m.blast = null
  const a = m.fighters[m.active]
  if (!m.core && !m.settling) {
    if (!m.charge) {
      a.angle = input.angle ?? a.angle
      if (!input.fire) {
        const dx = (input.walk ?? 0) * Math.min(180 * dt, m.travel)
        if (surface(m, a.x + dx) >= a.y + 30 - 3) {
          a.x += dx
          m.travel -= Math.abs(dx)
        }
        if (input.jump && !m.jumped && a.y + 30 >= surface(m, a.x) - 2) {
          a.vy = -455
          m.jumped = true
        }
      }
    }
    if (input.fire === 'press' || (input.fire === 'hold' && m.charge)) {
      m.charge = Math.min(1, m.charge + dt / 1.6)
    } else {
      if (input.fire === 'release' && m.charge) {
        const angle = a.angle * Math.PI / 180
        const speed = 340 + 1170 * m.charge
        const dx = Math.cos(angle), dy = -Math.sin(angle)
        m.core = { x: a.x + dx * 45, y: a.y + dy * 45, vx: dx * speed, vy: dy * speed }
      }
      m.charge = 0
    }
  }
  const p = m.core
  if (p) {
    p.x += p.vx * dt
    p.y += p.vy * dt
    p.vy += gravity * dt
    if (p.x < 0 || p.x >= width || p.y > floor) {
      m.core = null
      m.settling = true
    } else if (p.y >= surface(m, p.x) || m.fighters.some(f => f.hp && Math.hypot(p.x - f.x, p.y - f.y) <= 36)) {
      explode(m, p.x, p.y)
    }
  }
  let falling = false
  for (const f of m.fighters) {
    if (!f.hp) continue
    const nextX = f.x + f.vx * dt
    if (surface(m, nextX) >= f.y + 30 - 3) f.x = nextX
    else f.vx = 0
    f.vy += gravity * dt
    f.y += f.vy * dt
    const land = surface(m, f.x) - 30
    if (f.y > floor) {
      f.hp = 0
      if (f === a) {
        m.settling = true
        m.charge = 0
      }
    } else if (f.y >= land) {
      f.y = land
      f.vx = f.vy = 0
    } else falling = true
  }
  if (m.settling && !falling && !m.core && !m.blast) advance(m)
}
