import { pictureOf, seamOf } from './art.ts'
import { cellOf, keyOf } from './island.ts'
import type { Cell, PaintedSquare } from './types.ts'

export type Land = ReadonlyMap<string, PaintedSquare>

/** As a share of a square. The pictures of the seams are 24 pixels wide where a square is 88. */
const seamWidth = 24 / 88

const image = (source: string, x: number, y: number, width: number, height: number) =>
  `<image href="${source}" x="${x}" y="${y}" width="${width}" height="${height}" preserveAspectRatio="none"/>`

/** Neighbors of the same terrain grow into one region. A line runs only where the terrain changes or the land ends. */
export function groundMarkup(land: Land, size: number) {
  const isSame = ({ x, y }: Cell, terrain: PaintedSquare['terrain']) => land.get(keyOf({ x, y }))?.terrain === terrain
  const wide = seamWidth * size
  let squares = ''
  let seams = ''
  let edges = ''
  for (const [key, square] of land) {
    const cell = cellOf(key)
    const { terrain } = square
    const [x, y] = [cell.x * size, cell.y * size]
    squares += `<g data-cell="${key}">${image(pictureOf(square), x, y, size, size)}</g>`
    if (isSame({ x: cell.x + 1, y: cell.y }, terrain)) seams += image(seamOf(terrain, 'across'), x + size - wide / 2, y, wide, size)
    else edges += `M${x + size} ${y}v${size}`
    if (isSame({ x: cell.x, y: cell.y + 1 }, terrain)) seams += image(seamOf(terrain, 'level'), x, y + size - wide / 2, size, wide)
    else edges += `M${x} ${y + size}h${size}`
    if (!isSame({ x: cell.x - 1, y: cell.y }, terrain)) edges += `M${x} ${y}v${size}`
    if (!isSame({ x: cell.x, y: cell.y - 1 }, terrain)) edges += `M${x} ${y}h${size}`
  }
  return `${squares}${seams}<path class="coast" d="${edges}"/>`
}

/** Stars stand on a badge at the left edge. In the row, the second square has them at its right edge, away from the pawn in the middle. */
export function starsMarkup(land: Land, size: number, { isDraft = false } = {}) {
  return [...land].map(([key, { stars }]) => {
    if (stars === 0) return ''
    const { x, y } = cellOf(key)
    const shift = isDraft && x === 1 ? 67 : 0
    return `<g data-cell="${key}"><use href="#stars-${stars}" transform="translate(${x * size} ${y * size}) scale(${size / 100}) translate(${shift} 0)"/></g>`
  }).join('')
}
