import { bounds, cellsOf, legalPlacements, score } from './island.ts'
import {
  centerStrips, draftSlots, isTurned, seatAreas, seats, squareSize, type Point, type Rect,
} from './layout.ts'
import type { Cell, Island, Match, Placement, Player, Seat, Slot, Square, Tile, Turn } from './types.ts'

export type Move = { readonly placement?: Placement; readonly claim?: number }
/** `at` is the table pixel at the center of the tile's first square; `turn` is as in a Placement. */
export type Drag = { readonly seat: Seat; readonly at: Point; readonly turn: Turn }
export type Scene = {
  readonly match: Match
  /** Indexed by seat. */
  readonly moves: readonly Move[]
  readonly drags: readonly Drag[]
}

const seatNames = ['Coral', 'Amber', 'Indigo', 'Plum'] as const
const starSpots = [{ x: 22, y: 23 }, { x: 22, y: 77 }, { x: 46, y: 50 }] as const

const starsMarkup = (stars: Square['stars']) =>
  starSpots.slice(0, stars).map(({ x, y }) => `<use href="#star" x="${x}" y="${y}"/>`).join('')

function squareMarkup({ terrain, stars }: Square, { x, y }: Point, size: number, isMirrored = false) {
  const scale = size / 100
  const transform = isMirrored
    ? `translate(${x + size} ${y}) scale(${-scale} ${scale})`
    : `translate(${x} ${y}) scale(${scale})`
  return `<g transform="${transform}"><use href="#${terrain}" width="100" height="100"/><rect class="seam" width="100" height="100"/>${starsMarkup(stars)}</g>`
}

const describe = ({ squares }: Tile) =>
  squares.map(({ terrain, stars }) => stars ? `${terrain} ${stars} star` : terrain).join(' and ')

const cornerOf = ({ x, y }: Cell, size: number): Point => ({ x: x * size, y: y * size })

const tileMarkup = (tile: Tile, placement: Placement, size: number) =>
  cellsOf(placement).map((cell, index) => squareMarkup(tile.squares[index === 0 ? 0 : 1], cornerOf(cell, size), size)).join('')

function outlineOf(placement: Placement, size: number) {
  const [first, second] = cellsOf(placement)
  const x = Math.min(first.x, second.x) * size
  const y = Math.min(first.y, second.y) * size
  const width = (Math.abs(first.x - second.x) + 1) * size
  const height = (Math.abs(first.y - second.y) + 1) * size
  return `x="${x}" y="${y}" width="${width}" height="${height}"`
}

const wellTile = (tile: Tile) =>
  `<svg class="tile" viewBox="0 0 144 72" role="img" aria-label="${describe(tile)}">${
    tileMarkup(tile, { at: { x: 0, y: 0 }, turn: 0 }, 72)}</svg>`

const draftTile = ({ squares: [first, second] }: Tile) =>
  `<svg class="tile" viewBox="0 0 176 88" aria-hidden="true">${
    squareMarkup(first, { x: 0, y: 0 }, 88)}${squareMarkup(second, { x: 88, y: 0 }, 88, true)}</svg>`

const pawn = (seat: Seat, state = '') =>
  `<svg class="pawn ${state}" data-seat="${seat}" viewBox="0 0 56 56" aria-hidden="true"><use href="#pawn-${seat}"/></svg>`

function activeSeat({ phase, current }: Match): Seat | undefined {
  if (phase.kind === 'opening') return phase.pawns[0]
  if (phase.kind === 'playing') return current[phase.slot]?.claimedBy
  return undefined
}

function tileToPlace({ phase, current }: Match, seat: Seat): Tile | undefined {
  if (phase.kind === 'over') return undefined
  const from = phase.kind === 'playing' ? phase.slot : 0
  return current.slice(from).find(slot => slot.claimedBy === seat)?.tile
}

const isAt = ({ at, turn }: Placement) => (other: Placement) =>
  other.turn === turn && other.at.x === at.x && other.at.y === at.y

function canFinish(match: Match, move: Move, legal: readonly Placement[]) {
  const { phase, current, next } = match
  if (phase.kind === 'over') return false
  const open = phase.kind === 'opening' ? current : next
  const hasClaim = move.claim !== undefined && open[move.claim]?.claimedBy === undefined
  if (phase.kind === 'opening') return hasClaim
  const isPlaced = move.placement ? legal.some(isAt(move.placement)) : legal.length === 0
  return isPlaced && (hasClaim || next.length === 0)
}

function previewMarkup(tile: Tile, placement: Placement, size: number, isLegal: boolean) {
  const outline = outlineOf(placement, size)
  const marks = isLegal
    ? `<rect class="edge" ${outline}/>`
    : `<rect class="hatching" ${outline}/><rect class="edge" ${outline}/>`
  return `<g class="preview" data-legal="${isLegal}">${tileMarkup(tile, placement, size)}${marks}</g>`
}

function chartMarkup(island: Island, preview: string) {
  const size = squareSize(island.size)
  const { minX, maxX, minY, maxY } = bounds(island)
  const west = maxX - island.size + 1
  const north = maxY - island.size + 1
  const columns = minX + island.size - west
  const rows = minY + island.size - north
  const lines = [
    ...Array.from({ length: columns + 1 }, (_, i) => `M${(west + i) * size} ${north * size}v${rows * size}`),
    ...Array.from({ length: rows + 1 }, (_, i) => `M${west * size} ${(north + i) * size}h${columns * size}`),
  ].join('')
  const land = [...island.squares].map(([key, square]) => {
    const [x, y] = key.split(',')
    return squareMarkup(square, cornerOf({ x: Number(x), y: Number(y) }, size), size)
  }).join('')
  return `<rect class="shallows" x="${west * size}" y="${north * size}" width="${columns * size}" height="${rows * size}"/>
    <path class="grid" d="${lines}"/>${land}
    <use href="#harbor" width="${size}" height="${size}"/>${preview}`
}

function slidePosition(island: Island) {
  const size = squareSize(island.size)
  const { minX, maxX, minY, maxY } = bounds(island)
  return `translate(${252 - (minX + maxX + 1) / 2 * size}px, ${252 - (minY + maxY + 1) / 2 * size}px)`
}

function trayMarkup(
  { match, player, move, tile, legal, isHeld }: {
    match: Match; player: Player; move: Move; tile: Tile | undefined; legal: readonly Placement[]; isHeld: boolean
  },
) {
  const { seat, island } = player
  const isActive = activeSeat(match) === seat
  const isStuck = match.phase.kind === 'playing' && tile !== undefined && legal.length === 0
  const isOut = isHeld || move.placement !== undefined
  const caption = match.phase.kind === 'over' ? ''
    : isStuck ? 'No room'
    : isActive ? 'Your turn'
    : tile ? 'Plan ahead'
    : match.phase.kind === 'opening' ? 'Waiting' : 'Placed'
  const well = tile && !isOut ? wellTile(tile) : '<div class="tile empty"></div>'
  return `<header>${pawn(seat)}<h2>${seatNames[seat]}</h2><output aria-label="Score">${score(island)}</output></header>
    <div class="well">${well}<p>${caption}</p></div>
    <button class="rotate" ${move.placement ? '' : 'disabled'}><svg viewBox="0 0 32 32" aria-hidden="true"><use href="#turn"/></svg>Rotate</button>
    <button class="done" ${isActive && canFinish(match, move, legal) ? '' : 'disabled'}>${isStuck ? 'Discard' : 'Done'}</button>`
}

function slotMarkup(slot: Slot, { state, claim }: { state: string; claim: Seat | undefined }) {
  const { tile, claimedBy } = slot
  if (state === 'gone') return ''
  const mark = claimedBy !== undefined ? pawn(claimedBy, state === 'leaving' ? 'leaving' : '')
    : claim !== undefined ? pawn(claim, 'pending') : ''
  return `${draftTile(tile)}${mark}`
}

function slotState({ phase, current }: Match, column: 'current' | 'next', index: number, hasClaim: boolean) {
  if (phase.kind === 'over') return 'gone'
  if (phase.kind === 'opening') return column === 'current' && current[index]?.claimedBy === undefined ? 'open' : 'taken'
  if (column === 'next') return 'open'
  if (index < phase.slot) return 'gone'
  if (index > phase.slot) return current[index]?.claimedBy === undefined ? 'unclaimed' : 'taken'
  return hasClaim ? 'leaving' : 'active'
}

function roundOf({ players, deck, next }: Match) {
  const isShort = players.length === 2 && players[0]?.island.size === 5
  const total = isShort ? 6 : 12
  return { round: total - deck.length / 4 - (next.length > 0 ? 1 : 0), total }
}

function stripMarkup(match: Match, side: keyof typeof centerStrips) {
  const { round, total } = roundOf(match)
  const isOpening = match.phase.kind === 'opening'
  const hasNext = match.next.length > 0
  const labels = [isOpening ? 'Claim one' : 'Place now', hasNext ? 'Claim next' : '']
  const facing = side === 'north' ? labels.reverse() : labels
  const title = match.phase.kind === 'over' ? 'Game over'
    : !hasNext && !isOpening ? 'Last round' : `Round ${round} of ${total}`
  return `<div class="labels">${facing.map(label => `<span>${label}</span>`).join('')}</div>
    <p>${title}</p><button class="menu">Menu</button>`
}

const dots = (count: number) => Array.from({ length: count }, () => '<i></i>').join('')

function placeAt(element: HTMLElement | SVGElement, { x, y, width, height }: Rect) {
  Object.assign(element.style, { left: `${x}px`, top: `${y}px`, width: `${width}px`, height: `${height}px` })
}

export function createView(root: HTMLElement) {
  const drawn = new Map<Element, string>()
  const fill = (element: Element, markup: string) => {
    if (drawn.get(element) === markup) return
    drawn.set(element, markup)
    element.innerHTML = markup
  }

  function add(tag: string, className: string, area: Rect) {
    const element = document.createElement(tag)
    element.className = className
    placeAt(element, area)
    root.append(element)
    return element
  }

  const corners = seats.map(seat => {
    const areas = seatAreas[seat]
    const window = add('div', 'island', areas.island)
    window.innerHTML = '<svg viewBox="0 0 504 504"><rect class="deep" width="504" height="504"/><rect width="504" height="504" fill="url(#soundings)"/><g class="chart"></g></svg>'
    const tray = add('section', 'tray', areas.tray)
    tray.setAttribute('aria-label', seatNames[seat])
    for (const element of [window, tray]) {
      element.dataset.seat = String(seat)
      element.classList.toggle('turned', isTurned(seat))
    }
    return { seat, window, tray, chart: window.querySelector<SVGGElement>('.chart')! }
  })

  function addMarks({ x, width, outerX }: { x: number; width: number; outerX: number }) {
    return draftSlots.current.flatMap(({ y, height }, index) => {
      const marks = add('div', 'marks', { x: outerX, y, width: 12, height })
      marks.innerHTML = dots(index + 1)
      const arrow = { x: x + width / 2 - 20, y: y - 52, width: 40, height: 24 }
      return index > 0 ? [marks, add('div', 'order', arrow)] : [marks]
    })
  }
  addMarks({ ...draftSlots.current[0]!, outerX: 751 })
  const nextMarks = addMarks({ ...draftSlots.next[0]!, outerX: 1157 })
  for (const [index, { y, height }] of draftSlots.current.entries()) {
    add('div', 'marks', { x: 954, y, width: 12, height }).innerHTML = dots(index + 1)
  }

  const columns = (['current', 'next'] as const).map(name =>
    ({ name, slots: draftSlots[name].map(area => add('button', 'slot', area)) }))

  const strips = (['north', 'south'] as const).map(side => {
    const strip = add('section', 'strip', centerStrips[side])
    strip.setAttribute('aria-label', `Round, ${side} side`)
    strip.classList.toggle('turned', side === 'north')
    return { side, strip }
  })

  const floating = seats.map(seat => {
    const tile = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
    tile.classList.add('drag')
    tile.setAttribute('aria-hidden', 'true')
    root.append(tile)
    return { seat, tile }
  })

  return function render({ match, moves, drags }: Scene) {
    const active = activeSeat(match)

    for (const { seat, window, tray, chart } of corners) {
      const player = match.players.find(player => player.seat === seat)
      const { tile: floatingTile } = floating[seat]!
      window.hidden = tray.hidden = !player
      floatingTile.style.display = 'none'
      if (!player) continue
      const { island } = player
      const move = moves[seat] ?? {}
      const tile = tileToPlace(match, seat)
      const drag = drags.find(drag => drag.seat === seat)
      const legal = tile ? legalPlacements(island, tile) : []
      const size = squareSize(island.size)
      const preview = tile && move.placement
        ? previewMarkup(tile, move.placement, size, legal.some(isAt(move.placement))) : ''

      window.classList.toggle('active', seat === active)
      tray.classList.toggle('active', seat === active)
      fill(chart, chartMarkup(island, preview))
      chart.style.transform = slidePosition(island)
      fill(tray, trayMarkup({ match, player, move, tile, legal, isHeld: drag !== undefined }))

      if (!drag || !tile) continue
      const placement: Placement = { at: { x: 0, y: 0 }, turn: drag.turn }
      fill(floatingTile, `${tileMarkup(tile, placement, size)}<rect class="edge" ${outlineOf(placement, size)}/>`)
      floatingTile.style.display = ''
      floatingTile.style.width = floatingTile.style.height = `${size}px`
      floatingTile.style.transform =
        `translate(${drag.at.x - size / 2}px, ${drag.at.y - size / 2}px) rotate(${isTurned(seat) ? 180 : 0}deg)`
    }

    const claim = active === undefined ? undefined : moves[active]?.claim
    const claimColumn = match.phase.kind === 'opening' ? 'current' : 'next'
    for (const { name, slots } of columns) {
      for (const [index, button] of slots.entries()) {
        const slot = match[name][index]
        button.hidden = !slot
        if (!slot) continue
        const state = slotState(match, name, index, claim !== undefined)
        button.dataset.state = state
        const isClaim = name === claimColumn && index === claim
        const owner = slot.claimedBy === undefined ? 'open' : `claimed by ${seatNames[slot.claimedBy]}`
        button.setAttribute('aria-label', `${describe(slot.tile)}, ${owner}`)
        fill(button, slotMarkup(slot, { state, claim: isClaim ? active : undefined }))
      }
    }
    for (const mark of nextMarks) mark.hidden = match.next.length === 0
    for (const { side, strip } of strips) fill(strip, stripMarkup(match, side))
  }
}
