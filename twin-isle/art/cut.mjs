// Cuts the painted originals into the pictures in public/art. Needs ImageMagick and cwebp:
//   node art/cut.mjs <folder with landscapes-1.png to landscapes-3.png and lighthouse.png>
import { execFileSync } from 'node:child_process'
import { rmSync } from 'node:fs'
import { join } from 'node:path'
import { tmpdir } from 'node:os'

const from = process.argv[2]
const to = join(import.meta.dirname, '../public/art')
/** Pixels of the largest square on the table, in the row. */
const size = 88
const seamWidth = 24

// [sheet, x, y, side] in the original; `across` is a strip of plain ground for a seam between two squares side by side,
// `level` for a seam between one above the other. Without `level` the strip is turned.
const landscapes = {
  dunes: { squares: [[1, 20, 36, 310], [1, 306, 20, 310], [2, 4, 24, 290], [2, 258, 38, 366], [3, 6, 22, 306], [3, 300, 24, 324], [3, 630, 10, 392]], across: [1, 170, 40, 306], level: [1, 50, 275, 220] },
  palms: { squares: [[1, 636, 20, 336], [1, 970, 50, 276], [2, 632, 24, 312], [2, 916, 28, 336], [3, 6, 500, 320], [3, 314, 440, 304], [3, 628, 440, 310], [3, 936, 440, 316]], across: [1, 815, 40, 306] },
  lagoon: { squares: [[1, 4, 466, 300], [1, 304, 466, 322], [2, 6, 440, 310], [2, 308, 450, 314], [3, 2, 872, 320], [3, 300, 870, 322], [3, 632, 872, 314], [3, 944, 860, 308]], across: [1, 150, 460, 306] },
  meadow: { squares: [[1, 630, 436, 318], [1, 958, 440, 290], [2, 628, 432, 306], [2, 934, 430, 316]], across: [1, 805, 440, 306] },
  mangrove: { squares: [[1, 4, 840, 316], [1, 318, 840, 304], [2, 2, 850, 312], [2, 312, 840, 314]], across: [1, 170, 880, 306], brightness: 125 },
  volcano: { squares: [[1, 936, 880, 310], [1, 628, 880, 290], [2, 630, 876, 330], [2, 944, 848, 306]], across: [1, 780, 900, 306] },
}

// The same values as in src/style.css.
const paints = {
  coral: 'd9402f', amber: 'f0a11a', indigo: '2f55c9', plum: '8c3a9c',
  purple: '5b3be0', orange: 'f06f00', pink: 'e82c86', yellow: 'efc314', neutral: 'cfc8b2',
}

const magick = (args, input) => execFileSync('magick', args, { input, maxBuffer: 1 << 28 })
const scratch = join(tmpdir(), `twin-isle-art-${process.pid}.png`)
function save(name, args, input) {
  magick([...args, scratch], input)
  execFileSync('cwebp', ['-quiet', '-q', '86', '-alpha_q', '90', '-m', '6', '-sharp_yuv', scratch, '-o', join(to, `${name}.webp`)])
}
const crop = ([sheet, x, y, side], brightness = 100) =>
  [join(from, `landscapes-${sheet}.png`), '-crop', `${side}x${side}+${x}+${y}`, '+repage', '-modulate', brightness, '-filter', 'Lanczos', '-resize', `${size}x${size}!`]

const clamp = (value, low = 0, high = 1) => Math.min(high, Math.max(low, value))

/** Opaque in the middle, and gone at the long sides, so that a strip melts into both squares. */
const feather = isAcross => {
  const [width, height] = isAcross ? [seamWidth, size] : [size, seamWidth]
  const alpha = Buffer.alloc(width * height)
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    const [across, along] = isAcross ? [x, y] : [y, x]
    const distance = Math.hypot((across + 0.5 - seamWidth / 2) / (seamWidth / 2), (along + 0.5 - size / 2) / (size * 0.6))
    alpha[y * width + x] = 255 * clamp((1 - distance) / 0.55)
  }
  return { width, height, alpha }
}

for (const [terrain, { squares, across, level, brightness }] of Object.entries(landscapes)) {
  for (const [index, square] of squares.entries()) save(`${terrain}-${index}`, [...crop(square, brightness), '-unsharp', '0x0.6+0.5+0'])
  for (const isAcross of [true, false]) {
    const { width, height, alpha } = feather(isAcross)
    const turn = isAcross || level ? [] : ['-rotate', '90']
    const source = isAcross ? across : level ?? across
    save(`${terrain}-${isAcross ? 'across' : 'level'}`, [
      ...crop(source, brightness), ...turn, '-gravity', 'center', '-crop', `${width}x${height}+0+0`, '+repage',
      '(', '-size', `${width}x${height}`, '-depth', '8', 'gray:-', ')', '-alpha', 'off', '-compose', 'CopyOpacity', '-composite'], alpha)
  }
}

/** The original has red bands and a red roof. Each player's color takes their place, with the light and shade of the strokes. */
const side = size * 4
const original = magick([join(from, 'lighthouse.png'), '-resize', `${side}x${side}!`, '-depth', '8', 'rgb:-'])
const luma = (r, g, b) => 0.2126 * r + 0.7152 * g + 0.0722 * b
const redness = (r, g) => r < 60 ? 0 : clamp(((r - g) / r - 0.45) / 0.2)
let sum = 0, count = 0
for (let i = 0; i < original.length; i += 3) {
  const [r, g, b] = original.subarray(i, i + 3)
  if (redness(r, g) === 1 && r > 150) { sum += luma(r, g, b); count++ }
}
/** A little under the mean, so that most strokes have the exact color and only the grooves are darker. */
const middle = sum / count * 0.85
for (const [name, hex] of Object.entries(paints)) {
  const paint = [0, 2, 4].map(at => parseInt(hex.slice(at, at + 2), 16))
  const pixels = Buffer.from(original)
  for (let i = 0; i < pixels.length; i += 3) {
    const [r, g, b] = original.subarray(i, i + 3)
    const amount = redness(r, g), light = luma(r, g, b) / middle
    // The light behind the tower is paler than in the original, so that yellow and orange towers stand out, and no one takes it for sand.
    const isGlow = r > 120 && r > b && amount < 1
    for (const channel of [0, 1, 2]) {
      const plain = original[i + channel]
      const around = isGlow ? plain + ([255, 246, 218][channel] - plain) * 0.55 * clamp((r - 120) / 80) : plain
      const painted = light < 1 ? paint[channel] * light ** 0.35 : paint[channel] + (255 - paint[channel]) * clamp((light - 1.2) * 0.3, 0, 0.2)
      pixels[i + channel] = Math.round(around + (painted - around) * amount)
    }
  }
  save(`home-${name}`, ['-size', `${side}x${side}`, '-depth', '8', 'rgb:-', '-filter', 'Lanczos', '-resize', `${size}x${size}`, '-unsharp', '0x0.6+0.5+0'], pixels)
}
rmSync(scratch)
