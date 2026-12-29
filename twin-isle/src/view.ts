import { isRefused, type App, type Settling } from './app.ts'
import type { Change } from './changes.ts'
import { nameOf, trayGuide, turnGuide, type Target, type TrayGuide, type TurnGuide } from './guide.ts'
import { bounds, cellOf, cellsOf, createIsland, isLegal, keyOf, score } from './island.ts'
import {
  cellToTable, contains, controls, draftSlots, firstSquareCenter, homes, isTurned, rowArea, seatAreas, seats, sides, squareSize,
  type Point, type Rect, type Side,
} from './layout.ts'
import { result, tileToPlace } from './match.ts'
import * as motion from './motion.ts'
import { aimMs, pieceOf, type Aim } from './pieces.ts'
import { dragOf, isTileHeld, moveOf } from './plan.ts'
import {
  choicesOf, cornerMarkup, finalTrayMarkup, noteMarkup, pawn, pieceCornerMarkup, refusalText, resultMarkup, soundMarkup, stripMarkup, titleMarkup, type PieceState,
} from './screens.ts'
import { canStart } from './setup.ts'
import { claimColumn, doneButton } from './table.ts'
import type { Cell, Island, Match, Placement, Player, Seat, Slot, Square, Tile } from './types.ts'

const seatPaints = ['coral', 'amber', 'indigo', 'plum'] as const

export type Scene = Pick<App, 'setup' | 'match' | 'plan' | 'isAgain' | 'asking' | 'isMuted' | 'settling' | 'pieces' | 'strays' | 'colors'>

const outerStars = [{ x: 22, y: 23 }, { x: 22, y: 77 }] as const
const cornerStars = [{ x: 20, y: 21 }, { x: 80, y: 21 }, { x: 20, y: 79 }] as const

const draftStars = [{ x: 18, y: 17 }, { x: 18, y: 50 }, { x: 18, y: 83 }] as const

/** A draft tile's pawn covers the inner edge of both squares, so three stars shrink to fit one column at the outer edge. */
function starsMarkup(stars: Square['stars'], isDraft: boolean) {
  const spots = stars < 3 ? outerStars : isDraft ? draftStars : cornerStars
  const size = stars === 3 && isDraft ? 0.8 : 1
  return spots.slice(0, stars).map(({ x, y }) => `<use href="#star" transform="translate(${x} ${y}) scale(${size})"/>`).join('')
}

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
    return `<g data-cell="${key}">${squareMarkup(square, cornerOf(cellOf(key), size), size)}</g>`
  }).join('')
  return `<rect class="shallows" x="${west * size}" y="${north * size}" width="${columns * size}" height="${rows * size}"/>
    <path class="grid" d="${lines}"/>${land}
    <use href="#harbor" width="${size}" height="${size}"/>
    <rect class="shade" x="-1008" y="-1008" width="2016" height="2016"/>${preview}`
}

function slidePosition(island: Island) {
  const size = squareSize(island.size)
  const { minX, maxX, minY, maxY } = bounds(island)
  return `translate(${252 - (minX + maxX + 1) / 2 * size}px, ${252 - (minY + maxY + 1) / 2 * size}px)`
}

/** A line round the edge that runs out while a finished move can still be changed. */
const ringMarkup = ({ key, length }: Settling, width: number, height: number) =>
  `<svg class="ring" data-key='${key}' viewBox="0 0 ${width} ${height}" style="--time:${length}ms" aria-hidden="true"><rect width="${width}" height="${height}" rx="8" pathLength="1"/></svg>`

/** The same line, closing while a Piece comes to rest on a tile. */
const aimMarkup = ({ since }: Aim) =>
  `<svg class="ring aim" data-key="${since}" viewBox="0 0 176 88" style="--time:${aimMs}ms" aria-hidden="true"><rect width="176" height="88" rx="8" pathLength="1"/></svg>`

function trayMarkup(
  { player, tile, wanted, isOut, guide, leaving }: {
    player: Player; tile: Tile | undefined; wanted: Tile | undefined; isOut: boolean; guide: TrayGuide; leaving: Settling | undefined
  },
) {
  const { seat, island } = player
  const { heading, say, target } = guide
  const lit = (name: Target) => target === name ? 'lit' : ''
  const picture = target === 'slots' ? wanted ? wellTile(wanted) : `<svg class="pointer" viewBox="0 0 100 60" aria-hidden="true"><use href="#pointer"/></svg>`
    : tile && !isOut ? wellTile(tile) : ''
  return `<header>${pawn(seat)}<h2>${heading}</h2><output aria-label="Score">${score(island)}</output></header>
    <div class="well ${lit('tile')}">${picture}<p>${say}</p>${leaving ? ringMarkup(leaving, 176, 240) : ''}</div>
    <button class="rotate ${lit('rotate')}" ${isOut ? '' : 'hidden'}><svg viewBox="0 0 32 32" aria-hidden="true"><use href="#turn"/></svg>Rotate</button>`
}

function slotMarkup(slot: Slot, { state, claim, settling, aim }: { state: string; claim: Seat | undefined; settling: Settling | undefined; aim: Aim | undefined }) {
  const { tile, claimedBy } = slot
  if (state === 'gone') return ''
  const mark = claimedBy !== undefined ? pawn(claimedBy, state === 'leaving' ? 'leaving' : '')
    : claim !== undefined ? `${settling ? ringMarkup(settling, 176, 88) : ''}${pawn(claim, 'pending')}` : ''
  return `${draftTile(tile)}${mark}${aim ? aimMarkup(aim) : ''}`
}

function slotState({ phase, current }: Match, column: 'current' | 'next', index: number, { isPicking, isPlaced }: { isPicking: boolean; isPlaced: boolean }) {
  if (phase.kind === 'over') return 'gone'
  if (phase.kind === 'opening') return column === 'current' && current[index]?.claimedBy === undefined ? 'open' : 'taken'
  if (column === 'next') return isPicking ? 'open' : 'later'
  if (index < phase.slot) return 'gone'
  if (current[index]?.claimedBy === undefined) return 'unclaimed'
  return isPlaced ? 'leaving' : 'owned'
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
    tray.setAttribute('aria-label', nameOf({}, seat))
    const badge = add('div', 'badge', areas.badge)
    badge.innerHTML = pawn(seat)
    for (const element of [window, tray, badge]) {
      element.dataset.seat = String(seat)
      element.classList.toggle('turned', isTurned(seat))
    }
    return { seat, window, tray, badge, chart: window.querySelector<SVGGElement>('.chart')! }
  })

  const plates = {
    current: add('div', 'plate', { x: 749, y: 230, width: 214, height: 620 }),
    next: add('div', 'plate', { x: 957, y: 230, width: 214, height: 620 }),
  }

  function addMarks(name: 'current' | 'next', { x, width, outerX }: { x: number; width: number; outerX: number }) {
    return draftSlots.current.flatMap(({ y, height }, index) => {
      const marks = add('div', 'marks', { x: outerX, y, width: 12, height })
      marks.innerHTML = dots(index + 1)
      const arrow = { x: x + width / 2 - 20, y: y - 52, width: 40, height: 24 }
      return index > 0 ? [marks, add('div', `order ${name}`, arrow)] : [marks]
    })
  }
  const currentMarks = addMarks('current', { ...draftSlots.current[0]!, outerX: 751 })
  const nextMarks = addMarks('next', { ...draftSlots.next[0]!, outerX: 1157 })
  const middleMarks = draftSlots.current.map(({ y, height }, index) => {
    const marks = add('div', 'marks', { x: 954, y, width: 12, height })
    marks.innerHTML = dots(index + 1)
    return marks
  })

  const orders = { current: [...root.querySelectorAll('.order.current')], next: [...root.querySelectorAll('.order.next')] }

  const columns = (['current', 'next'] as const).map(name =>
    ({ name, slots: draftSlots[name].map(area => add('button', 'slot', area)) }))

  function addFacing(tag: string, className: string, area: Readonly<Record<Side, Rect>>, label?: string) {
    return sides.map(side => {
      const element = add(tag, className, area[side])
      element.classList.toggle('turned', side === 'north')
      if (label) element.setAttribute('aria-label', label)
      return element
    })
  }
  function addButtons(className: string, area: Readonly<Record<Side, Rect>>, text: string) {
    const buttons = addFacing('button', className, area)
    for (const button of buttons) button.textContent = text
    return buttons
  }

  const seatButtons = seats.map(seat => {
    const button = add('button', 'corner', seatAreas[seat].island)
    button.dataset.seat = String(seat)
    button.classList.toggle('turned', isTurned(seat))
    return button
  })
  const notes = addFacing('section', 'note', controls.roundNote)
  const strips = addFacing('section', 'strip', controls.strip, 'Round')
  const results = addFacing('section', 'result', controls.result, 'Final scores')
  const titles = addFacing('header', 'title', controls.title)
  const pickLabels = addFacing('p', 'pick-with', controls.pickWith)
  for (const label of pickLabels) label.textContent = 'Pick with'
  const choices = {
    fingers: addFacing('button', 'choice', controls.fingers),
    pieces: addFacing('button', 'choice', controls.pieces),
    five: addFacing('button', 'choice', controls.five),
    seven: addFacing('button', 'choice', controls.seven),
    centered: addFacing('button', 'choice', controls.centered),
    complete: addFacing('button', 'choice', controls.complete),
  }
  const startButtons = addButtons('start', controls.start, 'Start')
  const newGameButtons = addButtons('plain', controls.newGame, 'New game')
  const endButtons = [...addButtons('plain', controls.again, 'Play again'), ...addButtons('plain', controls.change, 'Start screen')]
  const soundButtons = addFacing('button', 'plain sound', controls.sound)
  const questions = addFacing('section', 'question', controls.question)
  for (const question of questions) question.innerHTML = '<h2>Start a new game?</h2><p>This game will be lost.</p>'
  const keepButtons = addButtons('answer', controls.keep, 'Keep playing')
  const leaveButtons = addButtons('answer', controls.end, 'End this game')

  const floating = seats.map(seat => {
    const tile = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
    tile.classList.add('drag')
    tile.setAttribute('aria-hidden', 'true')
    root.append(tile)
    const points = document.createElement('div')
    points.className = 'points'
    points.classList.toggle('turned', isTurned(seat))
    root.append(points)
    return { seat, tile, points }
  })

  const pads = seats.map(seat => {
    const { x, y } = seatAreas[seat].badge
    const pad = add('div', 'pad', { x: x - 16, y: y - 16, width: 120, height: 120 })
    pad.dataset.seat = String(seat)
    return pad
  })
  const halos = seats.map(seat => {
    const halo = add('div', 'halo', { x: 0, y: 0, width: 160, height: 160 })
    halo.dataset.seat = String(seat)
    return halo
  })
  const notices = seats.concat(seats).map(() => add('p', 'notice', { x: 0, y: 0, width: 156, height: 84 }))

  const doneTile = add('button', 'done', { x: 0, y: 0, width: 0, height: 0 })
  doneTile.textContent = 'Done'

  const herald = add('div', 'herald', { x: 916, y: 496, width: 88, height: 88 })

  const show = (elements: readonly HTMLElement[], isShown: boolean) => {
    for (const element of elements) element.hidden = !isShown
  }

  const centerOn = (element: HTMLElement, { x, y }: Point, { width, height }: { width: number; height: number }) => {
    element.style.translate = `${x - width / 2}px ${y - height / 2}px`
  }

  let slotsOf: Seat | undefined
  let painted = ''
  /** Changes the seats only when a color changes, because it restyles the whole table. */
  function paintSeats({ setup, colors }: Scene) {
    const paints = seats.map(seat => setup.pickWith === 'fingers' ? seatPaints[seat] : colors.get(seat) ?? 'neutral')
    if (painted === paints.join()) return
    painted = paints.join()
    root.classList.toggle('by-piece', setup.pickWith === 'pieces')
    for (const [seat, paint] of paints.entries()) {
      root.style.setProperty(`--seat-${seat}`, `var(--${paint})`)
      root.style.setProperty(`--on-seat-${seat}`, `var(--on-${paint})`)
    }
  }

  function renderPieces({ setup, match, pieces, strays }: Scene) {
    const isUsed = setup.pickWith === 'pieces' && match?.phase.kind !== 'over'
    for (const seat of seats) {
      const pad = pads[seat]!
      const sighting = pieceOf(pieces, seat)
      const isPlaying = match?.players.some(player => player.seat === seat) ?? true
      pad.hidden = !isUsed || !isPlaying
      pad.classList.toggle('empty', !pieces.owners.has(seat))
      const halo = halos[seat]!
      halo.hidden = !isUsed || !sighting?.isHere || contains(homes[seat]!, sighting)
      if (sighting) centerOn(halo, sighting, { width: 160, height: 160 })
    }
    for (const [index, notice] of notices.entries()) {
      const stray = strays[index]
      notice.hidden = !isUsed || !match || !stray
      if (!stray) continue
      const { seat, advice, x, y } = stray
      const size = isRefused(stray) ? { width: 208, height: 92 } : { width: 156, height: 84 }
      Object.assign(notice.style, { width: `${size.width}px`, height: `${size.height}px` })
      const isNorth = seat === undefined ? y < 540 : isTurned(seat)
      if (seat === undefined) delete notice.dataset.seat
      else notice.dataset.seat = String(seat)
      notice.classList.toggle('turned', isNorth)
      notice.classList.toggle('refused', isRefused(stray))
      fill(notice, isRefused(stray) ? refusalText(stray) : advice === 'again' ? 'Lift it. Then put it on a tile' : 'Take this Piece back')
      const spot = isRefused(stray) ? { x: x + (x < 960 ? 200 : -200), y: y + (isNorth ? 20 : -20) }
        : contains(rowArea, stray) ? { x: x + (x < 960 ? -168 : 168), y } : { x, y: y + (isNorth ? -130 : 130) }
      centerOn(notice, spot, size)
    }
  }

  function pieceCorner({ colors, pieces, strays }: Scene, seat: Seat, isSeated: boolean) {
    const own = pieceOf(pieces, seat)
    const refused = strays.filter(isRefused).find(stray => stray.seat === seat)
    return pieceCornerMarkup({ colors }, seat, {
      isSeated,
      piece: !own ? 'none' : own.isHere ? 'here' : 'away',
      refusal: refused && refusalText(refused),
    })
  }

  function renderStart(scene: Scene) {
    const { setup } = scene
    for (const { seat, window, chart } of corners) {
      const isSeated = setup.seats.includes(seat)
      const button = seatButtons[seat]!
      const island = createIsland(setup.size)
      window.hidden = false
      window.classList.remove('acts', 'places', 'rests', 'busy', 'lit')
      button.classList.toggle('seated', isSeated)
      button.setAttribute('aria-pressed', String(isSeated))
      fill(button, setup.pickWith === 'pieces' ? pieceCorner(scene, seat, isSeated) : cornerMarkup(scene, seat, isSeated))
      fill(chart, isSeated ? chartMarkup(island, '') : '')
      chart.style.transform = slidePosition(island)
    }
    for (const title of titles) fill(title, titleMarkup(setup))
    for (const { name, markup, isChosen, isOpen } of choicesOf(setup)) {
      for (const button of choices[name]) {
        fill(button, markup)
        button.setAttribute('aria-pressed', String(isChosen))
        button.toggleAttribute('disabled', !isOpen)
      }
    }
    for (const button of startButtons) button.toggleAttribute('disabled', !canStart(setup))
  }

  function renderSeats({ match, plan, isAgain, settling, pieces, strays, colors }: Scene & { match: Match }, turn: TurnGuide | undefined, bonuses: Scene['setup']['bonuses']) {
    const winners = turn ? [] : result(match, bonuses).winners
    const wantedSlot = turn && (pieces.aim?.slot ?? moveOf(plan, turn.seat).claim)
    const wanted = wantedSlot === undefined ? undefined : match[claimColumn(match)][wantedSlot]?.tile
    for (const { seat, window, tray, badge, chart } of corners) {
      const player = match.players.find(player => player.seat === seat)
      window.hidden = tray.hidden = badge.hidden = !player
      if (!player) continue
      const guide = trayGuide({ match, plan, isAgain, pieces, strays, colors }, seat)
      const role = turn ? guide.role : winners.includes(seat) ? 'acts' : undefined
      for (const element of [window, tray, badge]) {
        for (const name of ['acts', 'places', 'rests'] as const) element.classList.toggle(name, role === name)
      }
      const { island } = player
      const { placement } = moveOf(plan, seat)
      const tile = tileToPlace(match, seat)
      const drag = dragOf(plan, seat)
      const size = squareSize(island.size)
      const preview = tile && placement
        ? previewMarkup(tile, placement, size, isLegal(island, tile, placement)) : ''

      window.classList.toggle('busy', drag !== undefined || placement !== undefined)
      window.classList.toggle('lit', turn !== undefined && guide.target === 'island')
      if (isTileHeld(plan, seat)) motion.holdStill(chart)
      fill(chart, chartMarkup(island, preview))
      chart.style.transform = slidePosition(island)
      fill(tray, turn ? trayMarkup({
        player, tile, wanted,
        isOut: drag !== undefined || placement !== undefined,
        leaving: seat === turn.seat && turn.target === undefined ? settling : undefined,
        guide,
      }) : finalTrayMarkup({ colors }, match, bonuses, seat))

      const isSnapped = placement !== undefined
      if (!drag || !tile || isSnapped) continue
      const { tile: floatingTile } = floating[seat]!
      const lifted: Placement = { at: { x: 0, y: 0 }, turn: drag.turn }
      const center = firstSquareCenter({ ...drag, size: island.size })
      fill(floatingTile, `${tileMarkup(tile, lifted, size)}<rect class="edge" ${outlineOf(lifted, size)}/>`)
      floatingTile.style.display = ''
      floatingTile.style.width = floatingTile.style.height = `${size}px`
      floatingTile.style.transform =
        `translate(${center.x - size / 2}px, ${center.y - size / 2}px) rotate(${isTurned(seat) ? 180 : 0}deg)`
    }
  }

  function renderDraft({ match, plan, settling, colors, pieces: { aim } }: Scene & { match: Match }, turn: TurnGuide | undefined) {
    const active = turn?.seat
    const claim = active === undefined ? undefined : moveOf(plan, active).claim
    const isPicking = turn?.target === 'slots'
    const column = claimColumn(match)
    const hasPick = turn !== undefined && match[column].some(({ claimedBy }) => claimedBy === undefined)
    const placedTiles = new Set(match.players.flatMap(({ seat, island }) => {
      const tile = tileToPlace(match, seat)
      const { placement } = moveOf(plan, seat)
      return tile && placement && !dragOf(plan, seat) && isLegal(island, tile, placement) ? [tile] : []
    }))
    for (const name of ['current', 'next'] as const) {
      const isLit = hasPick && name === column
      plates[name].hidden = !isLit
      plates[name].classList.toggle('closed', !isPicking)
      plates[name].dataset.seat = String(active)
      for (const mark of orders[name]) fill(mark, isLit ? pawn(turn.seat) : '')
    }
    root.classList.toggle('picking', isPicking)
    if (active !== undefined && slotsOf !== active) root.dataset.active = String(slotsOf = active)
    root.classList.toggle('picked', isPicking && claim !== undefined)
    const done = doneButton(match, plan)
    doneTile.hidden = !done
    if (done) {
      placeAt(doneTile, done.area)
      doneTile.dataset.seat = String(done.seat)
      doneTile.classList.toggle('turned', isTurned(done.seat))
    }
    for (const { name, slots } of columns) {
      for (const [index, button] of slots.entries()) {
        const slot = match[name][index]
        button.hidden = !slot
        if (!slot) continue
        const state = slotState(match, name, index, { isPicking, isPlaced: placedTiles.has(slot.tile) })
        button.dataset.state = state
        button.classList.toggle('lit', isPicking && name === column && slot.claimedBy === undefined && claim === undefined)
        const isClaim = name === column && index === claim
        const isLitSlot = name === column && index === aim?.slot
        const owner = slot.claimedBy === undefined ? 'open' : `claimed by ${nameOf({ colors }, slot.claimedBy)}`
        button.setAttribute('aria-label', `${describe(slot.tile)}, ${owner}`)
        fill(button, slotMarkup(slot, { state, claim: isClaim ? active : undefined, settling, aim: isLitSlot && !isClaim ? aim : undefined }))
      }
    }
  }

  function animate(change: Change, match: Match, slidFrom: readonly string[]) {
    switch (change.kind) {
      case 'placed': return animatePlacing(change, match, slidFrom[change.seat] ?? '')
      case 'turn': return announce(change.seat)
      case 'early': return motion.shake(corners[change.seat]!.tray)
      case 'dealt':
        for (const { name, slots } of columns) {
          for (const slot of slots) {
            if (name === 'next') motion.appear(slot, change.hasMoved ? 200 : 0)
            else if (change.hasMoved) motion.moveOver(slot, draftSlots.next[0]!.x - draftSlots.current[0]!.x)
          }
        }
        return
      case 'over':
        for (const element of [...results, ...strips]) motion.appear(element, 200)
        return
      case 'took': return motion.land(pads[change.seat]!, 0)
      case 'aimed':
      case 'claimed':
      case 'discarded': return
    }
  }

  function announce(seat: Seat) {
    const { badge } = corners[seat]!
    const { x, y } = seatAreas[seat].badge
    herald.innerHTML = pawn(seat)
    herald.dataset.seat = String(seat)
    herald.classList.toggle('turned', isTurned(seat))
    motion.fly(herald, { x: x - 916, y: y - 496 })
    motion.land(badge)
    for (const strip of strips) motion.swell(strip)
  }

  function animatePlacing(
    { seat, cells: [first, second], points }: Extract<Change, { kind: 'placed' }>, match: Match, slidFrom: string,
  ) {
    const island = match.players.find(player => player.seat === seat)?.island
    if (!island || !first || !second) return
    const { chart } = corners[seat]!
    const size = squareSize(island.size)
    const middle = { x: (first.x + second.x) / 2, y: (first.y + second.y) / 2 }
    for (const cell of [first, second]) {
      const square = chart.querySelector<SVGGElement>(`[data-cell="${keyOf(cell)}"]`)
      if (square) motion.settle(square, { x: (middle.x + 0.5) * size, y: (middle.y + 0.5) * size })
    }
    if (slidFrom !== chart.style.transform) motion.slide(chart, slidFrom, chart.style.transform)
    if (points === 0) return
    const { x, y } = cellToTable({ seat, size: island.size, bounds: bounds(island) }, middle)
    const label = floating[seat]!.points
    label.textContent = `+${points}`
    label.style.left = `${x - 60}px`
    label.style.top = `${y - 32}px`
    motion.rise(label, isTurned(seat) ? 64 : -64)
  }

  return function render(scene: Scene, changes: readonly Change[] = []) {
    const { setup, match, plan, asking, isMuted } = scene
    const isOver = match?.phase.kind === 'over'
    const isPlaying = match !== undefined && !isOver
    const slidFrom = corners.map(({ chart }) => chart.style.transform)

    show([...seatButtons, ...titles, ...pickLabels, ...Object.values(choices).flat(), ...startButtons], !match)
    show([...currentMarks, ...middleMarks, ...newGameButtons], isPlaying)
    show(nextMarks, isPlaying && match.next.length > 0)
    show(strips, match !== undefined)
    show(notes, isPlaying && match.next.length === 0)
    show([...results, ...endButtons], isOver)
    for (const elements of [questions, keepButtons, leaveButtons]) {
      for (const [index, element] of elements.entries()) element.hidden = sides[index] !== asking
    }
    for (const button of soundButtons) {
      fill(button, soundMarkup(isMuted))
      button.setAttribute('aria-label', isMuted ? 'Turn sound on' : 'Turn sound off')
    }
    for (const { tile } of floating) tile.style.display = 'none'
    paintSeats(scene)
    renderPieces(scene)

    if (!match) {
      for (const { tray, badge } of corners) tray.hidden = badge.hidden = true
      for (const { slots } of columns) show(slots, false)
      show([plates.current, plates.next, doneTile], false)
      return renderStart(scene)
    }
    const turn = turnGuide({ ...scene, match })
    renderSeats({ ...scene, match }, turn, setup.bonuses)
    renderDraft({ ...scene, match }, turn)
    for (const note of notes) fill(note, noteMarkup(match))
    for (const strip of strips) fill(strip, stripMarkup(scene, match, setup.bonuses, turn))
    if (isOver) for (const element of results) fill(element, resultMarkup(scene, match, setup.bonuses))
    for (const change of changes) animate(change, match, slidFrom)
  }
}
