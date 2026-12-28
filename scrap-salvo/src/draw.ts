import { camera, clamp, floor, width, type Match } from './game.ts'
import { controls, pads, type Contact } from './controls.ts'

const ink = '#171b32', paper = '#fff1ce', steel = '#383957'
const colors = ['#59efd2', '#ffc34f']
const names = ['Rivet', 'Watt', 'Socket', 'Sprocket']

export function draw(c: CanvasRenderingContext2D, m: Match, contacts: Contact[], arc: boolean[], device: boolean) {
  function box(x: number, y: number, w: number, h: number, color: string, r = 0) {
    c.fillStyle = color
    c.beginPath()
    c.roundRect(x, y, w, h, r)
    c.fill()
  }
  function dot(x: number, y: number, r: number, color: string) {
    c.fillStyle = color
    c.beginPath()
    c.arc(x, y, r, 0, 2 * Math.PI)
    c.fill()
  }
  function label(text: string, x: number, y: number, size: number, color = paper) {
    c.fillStyle = color
    c.font = `900 ${size}px system-ui, sans-serif`
    c.textAlign = 'center'
    c.textBaseline = 'middle'
    c.fillText(text, x, y)
  }
  const sky = c.createLinearGradient(0, 0, 0, floor)
  sky.addColorStop(0, '#7164a0')
  sky.addColorStop(.55, '#fb947c')
  sky.addColorStop(1, '#ffd584')
  c.fillStyle = sky
  c.fillRect(0, 0, 1920, floor)
  dot(1360, 296, 139, '#ffdc99')
  c.save()
  c.beginPath()
  c.rect(0, 0, 1920, floor)
  c.clip()
  const pan = camera(m)
  c.translate(-pan * .35, 0)
  for (let i = 0; i < 34; i++) {
    const x = i * 68, y = 430 + 64 * Math.sin(i * 18)
    box(x, y, 80, 380, '#a55970')
    box(x + 15, y - 32, 19, 40, '#a55970')
    for (let j = 0; j < 3; j++) box(x + 6 + j * 18, y + 15, 11, 16, '#eb8c79')
  }
  for (const x of [410, 1710]) {
    box(x, 196, 34, 390, '#684663')
    box(x - 85, 185, 340, 20, '#684663')
    box(x - 62, 158, 62, 28, '#684663')
    box(x + 221, 200, 5, 112, '#684663')
    dot(x + 223, 320, 19, '#684663')
    box(x + 183, 318, 80, 15, '#684663')
  }
  c.translate(-pan * .65, 0)
  for (let i = 0; i < 85; i++) {
    const x = i * 28, y = 568 + 38 * Math.sin(i * 7)
    box(x, y, 46, 320, '#583957')
    dot(x, y, 27, '#583957')
    dot(x, y, 13, '#87516a')
  }
  c.beginPath()
  c.moveTo(0, floor)
  for (let x = 0; x < width; x++) c.lineTo(x, m.ground[x])
  c.lineTo(width, floor)
  c.fillStyle = ink
  c.fill()
  c.strokeStyle = '#ffbb76'
  c.lineWidth = 7
  c.stroke()
  c.save()
  c.clip()
  for (let i = 0; i < 145; i++) {
    const x = i * 97 % width, y = 405 + i * 151 % 420
    box(x, y, 52, 18, steel, 4)
    dot(x + 9, y + 9, 4, ink)
  }
  c.restore()
  m.fighters.forEach((f, i) => {
    if (!f.hp) return
    const color = colors[f.side]
    c.save()
    c.translate(f.x, f.y)
    if (i === m.active && !m.core && !m.settling) {
      label(names[i].toUpperCase(), 0, -91, 23, ink)
      c.save()
      c.rotate(-f.angle * Math.PI / 180)
      for (let j = 1; j <= 5; j++) dot(33 + j * 20, 0, 7 - j * .65, paper)
      box(14, -9, 32, 18, ink, 4)
      box(37, -10, 7, 20, color)
      c.restore()
    }
    box(-37, -67, 74, 13, ink, 6)
    box(-34, -64, .68 * f.hp, 7, color, 3)
    for (const x of [-20, 20]) {
      dot(x, 20, 12, ink)
      dot(x, 20, 6, '#9090a7')
    }
    box(-33, -28, 66, 49, ink, [5, 22, 11, 16][i])
    box(-28, -23, 56, 38, color, [3, 18, 7, 13][i])
    box(-23, -17, 46, 21, ink, 8)
    for (const x of i % 3 ? [-11, 11] : [0]) dot(x, -7, i % 3 ? 5 : 8, paper)
    if (i < 2) {
      box(-3, -41, 6, 16, ink)
      dot(0, -42, 6, color)
    } else for (const x of [-25, 17]) box(x, -36, 8, 14, ink)
    c.restore()
  })
  if (m.core) {
    const { x, y } = m.core
    dot(x, Math.max(y, 25), 15, ink)
    dot(x, Math.max(y, 25), 9, '#fff369')
    if (y < 0) label('↑', x, 60, 26)
  }
  if (m.blast) {
    const { x, y, life } = m.blast
    c.globalAlpha = life / .35
    dot(x, y, 185 - life * 400, '#ff6734')
    dot(x, y, 105 - life * 250, paper)
    c.globalAlpha = 1
  }
  c.restore()
  const side = m.active % 2
  box(710, 24, 500, 66, ink, 24)
  label('SCRAP  /  SALVO', 960, 58, 35)
  box(0, floor, 1920, 280, ink)
  colors.forEach((color, s) => {
    const active = s === side && !m.result && !m.core && !m.settling
    const state = controls(contacts, s, arc[s])
    const x = s * 960
    c.save()
    c.translate(x, 0)
    box(12, 809, 936, 260, '#272c46', 25)
    box(33, 810, 894, 7, active ? color : steel, 4)
    const status = active ? names[m.active].toUpperCase() + '  •  YOUR TURN' : s ? 'GOLD' : 'MINT'
    label(status, s ? 704 : 256, 58, 29, color)
    c.globalAlpha = active ? 1 : .48
    label('MOVE', pads.move, 854, 24, color)
    label('AIM', pads.aim, 854, 24, color)
    box(44, 926, 262, 28, ink, 14)
    label('‹', 61, 936, 42)
    label('›', 290, 936, 42)
    box(172, 902, 6, 76, paper)
    if (arc[s]) {
      for (let i = 0; i <= 20; i++) dot(357 + i * 11.3, 970 - 66 * Math.sin(i * Math.PI / 20), 4, paper)
    }
    for (const [center, piece] of [[pads.move, state.move], [pads.aim, state.aim]] as const) {
      const px = piece?.x ?? center
      const py = center === pads.aim && arc[s] ? 970 - 66 * Math.cos(clamp(px - center, -113, 113) * Math.PI / 226) : 940
      dot(px, py, 43, piece ? color : steel)
      dot(px, py, 35, ink)
      label(!piece ? '+' : center === pads.aim && active ? Math.round(m.fighters[m.active].angle) + '°' : '◆', px, py, 22, color)
    }
    box(54, 1027, 242, 12, ink, 6)
    if (active) box(54, 1027, m.travel * 1.1, 12, color, 6)
    label(device ? arc[s] ? 'ARC  /  TAP TO ROTATE' : 'ROTATE  /  TAP FOR ARC' : 'DRAG TO AIM', pads.aim, 1035, 17)
    if (device) {
      label('TAP', pads.jump, 848, 19, color)
      label('HOLD FINGER', pads.fire, 848, 19, color)
    }
    dot(pads.jump, 943, 70, active && m.jumped ? ink : steel)
    label(active && m.jumped ? 'USED' : 'JUMP', pads.jump, 943, 24)
    dot(pads.fire, 943, 78, ink)
    dot(pads.fire, 943, 68, color)
    label('FIRE', pads.fire, 932, 30, ink)
    label(active && m.charge ? Math.round(m.charge * 100) + '%' : 'HOLD', pads.fire, 966, 20, ink)
    if (active && m.charge) {
      c.beginPath()
      c.arc(pads.fire, 943, 77, -Math.PI / 2, Math.PI * (2 * m.charge - .5))
      c.strokeStyle = paper
      c.stroke()
    }
    c.restore()
  })
  if (m.result) {
    box(0, 0, 1920, floor, '#171b32cc')
    label(m.result, 960, 329, 80)
    box(780, 421, 360, 108, paper, 32)
    label('REPLAY', 960, 475, 39, ink)
  }
}
