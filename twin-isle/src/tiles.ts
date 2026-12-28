import type { Square, Terrain, Tile } from './types.ts'

const square = (terrain: Terrain, stars: Square['stars'] = 0): Square => ({ terrain, stars })
const dunes = square('dunes')
const palms = square('palms')
const lagoon = square('lagoon')
const meadow = square('meadow')
const mangrove = square('mangrove')
const volcano = square('volcano')

const pairs: readonly Tile['squares'][] = [
  [dunes, dunes],
  [dunes, dunes],
  [palms, palms],
  [palms, palms],
  [palms, palms],
  [palms, palms],
  [lagoon, lagoon],
  [lagoon, lagoon],
  [lagoon, lagoon],
  [meadow, meadow],
  [meadow, meadow],
  [mangrove, mangrove],
  [dunes, palms],
  [dunes, lagoon],
  [dunes, meadow],
  [dunes, mangrove],
  [palms, lagoon],
  [palms, meadow],
  [square('dunes', 1), palms],
  [square('dunes', 1), lagoon],
  [square('dunes', 1), meadow],
  [square('dunes', 1), mangrove],
  [square('dunes', 1), volcano],
  [square('palms', 1), dunes],
  [square('palms', 1), dunes],
  [square('palms', 1), dunes],
  [square('palms', 1), dunes],
  [square('palms', 1), lagoon],
  [square('palms', 1), meadow],
  [square('lagoon', 1), dunes],
  [square('lagoon', 1), dunes],
  [square('lagoon', 1), palms],
  [square('lagoon', 1), palms],
  [square('lagoon', 1), palms],
  [square('lagoon', 1), palms],
  [dunes, square('meadow', 1)],
  [lagoon, square('meadow', 1)],
  [dunes, square('mangrove', 1)],
  [meadow, square('mangrove', 1)],
  [square('volcano', 1), dunes],
  [dunes, square('meadow', 2)],
  [lagoon, square('meadow', 2)],
  [dunes, square('mangrove', 2)],
  [meadow, square('mangrove', 2)],
  [square('volcano', 2), dunes],
  [mangrove, square('volcano', 2)],
  [mangrove, square('volcano', 2)],
  [dunes, square('volcano', 3)],
]

export const tiles: readonly Tile[] = pairs.map((squares, index) => ({ number: index + 1, squares }))
