import type { Cell, Island, Placement, Terrain, Tile, Turn } from './types.ts'

const turns: readonly Turn[] = [0, 1, 2, 3]
const steps = [{ x: 1, y: 0 }, { x: 0, y: 1 }, { x: -1, y: 0 }, { x: 0, y: -1 }] as const

const step = (cell: Cell, turn: Turn): Cell => ({ x: cell.x + steps[turn].x, y: cell.y + steps[turn].y })
const isStart = ({ x, y }: Cell) => x === 0 && y === 0

export const keyOf = ({ x, y }: Cell) => `${x},${y}`

export function cellOf(key: string): Cell {
  const [x, y] = key.split(',')
  return { x: Number(x), y: Number(y) }
}

export const createIsland = (size: Island['size']): Island => ({ size, squares: new Map() })

export const cellsOf = ({ at, turn }: Placement): readonly [Cell, Cell] => [at, step(at, turn)]

export function bounds(island: Island) {
  const cells = [{ x: 0, y: 0 }, ...[...island.squares.keys()].map(cellOf)]
  const xs = cells.map(cell => cell.x)
  const ys = cells.map(cell => cell.y)
  return { minX: Math.min(...xs), maxX: Math.max(...xs), minY: Math.min(...ys), maxY: Math.max(...ys) }
}

const connects = (island: Island, cell: Cell, terrain: Terrain) =>
  turns.some(turn => {
    const neighbor = step(cell, turn)
    return isStart(neighbor) || island.squares.get(keyOf(neighbor))?.terrain === terrain
  })

const knownPlacements = new WeakMap<Island, Map<Tile, readonly Placement[]>>()

/** Remembered, because the view asks many times for every contact frame of a drag. */
export function legalPlacements(island: Island, tile: Tile): readonly Placement[] {
  const known = knownPlacements.get(island) ?? new Map<Tile, readonly Placement[]>()
  knownPlacements.set(island, known)
  const placements = known.get(tile) ?? findPlacements(island, tile)
  known.set(tile, placements)
  return placements
}

function findPlacements(island: Island, tile: Tile): readonly Placement[] {
  const { minX, maxX, minY, maxY } = bounds(island)
  const reach = island.size - 1
  const isOpen = (cell: Cell) =>
    cell.x >= maxX - reach && cell.x <= minX + reach &&
    cell.y >= maxY - reach && cell.y <= minY + reach &&
    !isStart(cell) && !island.squares.has(keyOf(cell))

  const placements: Placement[] = []
  for (let y = maxY - reach; y <= minY + reach; y++) {
    for (let x = maxX - reach; x <= minX + reach; x++) {
      for (const turn of turns) {
        const placement = { at: { x, y }, turn }
        const cells = cellsOf(placement)
        const matches = tile.squares.some(({ terrain }, index) => {
          const cell = cells[index]
          return cell !== undefined && connects(island, cell, terrain)
        })
        if (matches && cells.every(isOpen)) placements.push(placement)
      }
    }
  }
  return placements
}

export const isLegal = (island: Island, tile: Tile, { at, turn }: Placement) =>
  legalPlacements(island, tile).some(legal => legal.turn === turn && legal.at.x === at.x && legal.at.y === at.y)

export function place(island: Island, tile: Tile, placement: Placement): Island {
  const { at, turn } = placement
  if (!isLegal(island, tile, placement)) throw new Error(`Tile ${tile.number} cannot go at ${keyOf(at)} with turn ${turn}`)
  const [first, second] = cellsOf(placement)
  const squares = new Map(island.squares)
    .set(keyOf(first), tile.squares[0])
    .set(keyOf(second), tile.squares[1])
  return { ...island, squares }
}

export function regions(island: Island): readonly { terrain: Terrain; squares: number; stars: number }[] {
  const seen = new Set<string>()
  const found: { terrain: Terrain; squares: number; stars: number }[] = []
  for (const [start, { terrain }] of island.squares) {
    if (seen.has(start)) continue
    seen.add(start)
    const region = { terrain, squares: 0, stars: 0 }
    const queue = [start]
    for (const key of queue) {
      region.squares++
      region.stars += island.squares.get(key)?.stars ?? 0
      for (const turn of turns) {
        const neighbor = keyOf(step(cellOf(key), turn))
        if (seen.has(neighbor) || island.squares.get(neighbor)?.terrain !== terrain) continue
        seen.add(neighbor)
        queue.push(neighbor)
      }
    }
    found.push(region)
  }
  return found
}

export const score = (island: Island) =>
  regions(island).reduce((total, { squares, stars }) => total + squares * stars, 0)

export function bonuses(island: Island) {
  const { minX, maxX, minY, maxY } = bounds(island)
  const reach = (island.size - 1) / 2
  const isCentered = minX === -reach && maxX === reach && minY === -reach && maxY === reach
  const isComplete = island.squares.size === island.size ** 2 - 1
  return { centered: isCentered ? 10 : 0, complete: isComplete ? 5 : 0 }
}
