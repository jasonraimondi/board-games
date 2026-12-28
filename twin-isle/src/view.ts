import type { App } from './app.ts'
import { gameChoices } from './deal.ts'
import { bounds, cellsOf, isLegal, legalPlacements, score } from './island.ts'
import {
  centerStrips, draftSlots, firstSquareCenter, isTurned, newGamePanels, resultAreas, seatAreas, seats, squareSize,
  type Point, type Rect, type Side,
} from './layout.ts'
import { result, tileToPlace } from './match.ts'
import { dragOf, moveOf, readyMove } from './plan.ts'
import { turnState } from './table.ts'
import type { Cell, Island, Match, Placement, Player, Seat, Slot, Square, Tile } from './types.ts'

export type Scene = Pick<App, 'match' | 'plan' | 'menu'>

const seatNames = ['Coral', 'Amber', 'Indigo', 'Plum'] as const
const outerStars = [{ x: 22, y: 23 }, { x: 22, y: 77 }, { x: 46, y: 50 }] as const
const cornerStars = [{ x: 20, y: 21 }, { x: 80, y: 21 }, { x: 20, y: 79 }] as const

/** A draft tile's pawn covers the inner edge of both squares, so three stars can use the corners only on an island. */
const starsMarkup = (stars: Square['stars'], isDraft: boolean) =>
  (stars === 3 && !isDraft ? cornerStars : outerStars).slice(0, stars).map(({ x, y }) => `<use href="#star" x="${x}" y="${y}"/>`).join('')

function squareMarkup({ terrain, stars }: Square, { x, y }: Point, size: number, draftSide?: 'left' | 'right') {
  const scale = size / 100
  const transform = draftSide === 'right'
    ? `translate(${x + size} ${y}) scale(${-scale} ${scale})`
    : `translate(${x} ${y}) scale(${scale})`
  return `<g transform="${transform}"><use href="#${terrain}" width="100" height="100"/><rect class="seam" width="100" height="100"/>${starsMarkup(stars, draftSide !== undefined)}</g>`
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
    squareMarkup(first, { x: 0, y: 0 }, 88, 'left')}${squareMarkup(second, { x: 88, y: 0 }, 88, 'right')}</svg>`

const pawn = (seat: Seat, state = '') =>
  `<svg class="pawn ${state}" data-seat="${seat}" viewBox="0 0 56 56" aria-hidden="true"><use href="#pawn-${seat}"/></svg>`

function previewMarkup(tile: Tile, placement: Placement, size: number, fits: boolean) {
  const outline = outlineOf(placement, size)
  const marks = fits
    ? `<rect class="edge" ${outline}/>`
    : `<rect class="hatching" ${outline}/><rect class="edge" ${outline}/>`
  return `<g class="preview" data-legal="${fits}">${tileMarkup(tile, placement, size)}${marks}</g>`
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
  { match, player, tile, isOut, isActive, isReady }: {
    match: Match; player: Player; tile: Tile | undefined; isOut: boolean; isActive: boolean; isReady: boolean
  },
) {
  const { seat, island } = player
  const isStuck = tile !== undefined && legalPlacements(island, tile).length === 0
  const caption = match.phase.kind === 'over' ? ''
    : isStuck ? 'No room'
    : isActive ? 'Your turn'
    : tile ? 'Plan ahead'
    : match.phase.kind === 'opening' ? 'Waiting' : 'Placed'
  const well = tile && !isOut ? wellTile(tile) : '<div class="tile empty"></div>'
  return `<header>${pawn(seat)}<h2>${seatNames[seat]}</h2><output aria-label="Score">${score(island)}</output></header>
    <div class="well">${well}<p>${caption}</p></div>
    <button class="rotate" ${isOut ? '' : 'disabled'}><svg viewBox="0 0 32 32" aria-hidden="true"><use href="#turn"/></svg>Rotate</button>
    <button class="done" ${isReady ? '' : 'disabled'}>${isStuck ? 'Discard' : 'Done'}</button>`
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
  const labels = [match.phase.kind === 'over' ? '' : isOpening ? 'Claim one' : 'Place now', hasNext ? 'Claim next' : '']
  const facing = side === 'north' ? labels.reverse() : labels
  const title = match.phase.kind === 'over' ? 'Game over'
    : !hasNext && !isOpening ? 'Last round' : `Round ${round} of ${total}`
  return `<div class="labels">${facing.map(label => `<span>${label}</span>`).join('')}</div>
    <p>${title}</p><button class="menu">Menu</button>`
}

function resultMarkup(match: Match) {
  const { scores, winners } = result(match)
  const verdict = winners.length > 1 ? 'Shared win' : 'Wins'
  const rows = scores.map(({ seat, score }) =>
    `<tr>
      <td>${pawn(seat)}</td><th scope="row">${seatNames[seat]}</th>
      <td>${winners.includes(seat) ? verdict : ''}</td><td class="score">${score}</td>
    </tr>`).join('')
  return `<table>${rows}</table>`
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
  const currentMarks = addMarks({ ...draftSlots.current[0]!, outerX: 751 })
  const nextMarks = addMarks({ ...draftSlots.next[0]!, outerX: 1157 })
  const middleMarks = draftSlots.current.map(({ y, height }, index) => {
    const marks = add('div', 'marks', { x: 954, y, width: 12, height })
    marks.innerHTML = dots(index + 1)
    return marks
  })

  const columns = (['current', 'next'] as const).map(name =>
    ({ name, slots: draftSlots[name].map(area => add('button', 'slot', area)) }))

  const strips = (['north', 'south'] as const).map(side => {
    const strip = add('section', 'strip', centerStrips[side])
    strip.setAttribute('aria-label', `Round, ${side} side`)
    strip.classList.toggle('turned', side === 'north')
    return { side, strip }
  })

  const sides: readonly Side[] = ['north', 'south']
  function addFacing(tag: string, className: string, area: Rect, side: Side) {
    const element = add(tag, className, area)
    element.classList.toggle('turned', side === 'north')
    return element
  }

  const results = sides.map(side => addFacing('section', 'result', resultAreas[side], side))
  for (const element of results) element.setAttribute('aria-label', 'Final scores')

  const panels = sides.map(side => {
    const { panel, choices, close } = newGamePanels[side]
    const heading = addFacing('section', 'panel', panel, side)
    heading.innerHTML = '<h2>New game</h2>'
    const buttons = [...choices, close].map((area, index) => {
      const button = addFacing('button', 'choice', area, side)
      button.textContent = gameChoices[index]?.label ?? 'Close'
      return button
    })
    return { side, elements: [heading, ...buttons] }
  })

  const floating = seats.map(seat => {
    const tile = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
    tile.classList.add('drag')
    tile.setAttribute('aria-hidden', 'true')
    root.append(tile)
    return { seat, tile }
  })

  return function render({ match, plan, menu }: Scene) {
    const turn = turnState(match)
    const active = turn.active?.seat
    const isReady = readyMove(plan, turn) !== undefined

    for (const { seat, window, tray, chart } of corners) {
      const player = match.players.find(player => player.seat === seat)
      const { tile: floatingTile } = floating[seat]!
      window.hidden = tray.hidden = !player
      floatingTile.style.display = 'none'
      if (!player) continue
      const { island } = player
      const { placement } = moveOf(plan, seat)
      const tile = tileToPlace(match, seat)
      const drag = dragOf(plan, seat)
      const size = squareSize(island.size)
      const preview = tile && placement
        ? previewMarkup(tile, placement, size, isLegal(island, tile, placement)) : ''

      window.classList.toggle('active', seat === active)
      tray.classList.toggle('active', seat === active)
      fill(chart, chartMarkup(island, preview))
      chart.style.transform = slidePosition(island)
      fill(tray, trayMarkup({
        match, player, tile,
        isOut: drag !== undefined || placement !== undefined,
        isActive: seat === active,
        isReady: seat === active && isReady,
      }))

      const isSnapped = placement !== undefined
      if (!drag || !tile || isSnapped) continue
      const lifted: Placement = { at: { x: 0, y: 0 }, turn: drag.turn }
      const center = firstSquareCenter({ ...drag, size: island.size })
      fill(floatingTile, `${tileMarkup(tile, lifted, size)}<rect class="edge" ${outlineOf(lifted, size)}/>`)
      floatingTile.style.display = ''
      floatingTile.style.width = floatingTile.style.height = `${size}px`
      floatingTile.style.transform =
        `translate(${center.x - size / 2}px, ${center.y - size / 2}px) rotate(${isTurned(seat) ? 180 : 0}deg)`
    }

    const claim = active === undefined ? undefined : moveOf(plan, active).claim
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
    const isOver = match.phase.kind === 'over'
    for (const mark of [...currentMarks, ...middleMarks]) mark.hidden = isOver
    for (const mark of nextMarks) mark.hidden = match.next.length === 0
    for (const element of results) {
      element.hidden = !isOver
      if (isOver) fill(element, resultMarkup(match))
    }
    for (const { side, elements } of panels) {
      for (const element of elements) element.hidden = side !== menu
    }
    for (const { side, strip } of strips) fill(strip, stripMarkup(match, side))
  }
}
