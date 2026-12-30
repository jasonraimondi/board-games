import type { PaintedSquare, Terrain } from './types.ts'

export const paints = ['coral', 'amber', 'indigo', 'plum', 'purple', 'orange', 'pink', 'yellow', 'neutral'] as const
export type Paint = typeof paints[number]

const terrains = ['dunes', 'palms', 'lagoon', 'meadow', 'mangrove', 'volcano'] as const satisfies readonly Terrain[]
/** The common terrains have more, because their regions grow larger. */
export const pictureCounts: Readonly<Record<Terrain, number>> = { dunes: 7, palms: 8, lagoon: 8, meadow: 4, mangrove: 4, volcano: 4 }

const file = (name: string) => `./art/${name}.webp`

export const pictureOf = ({ terrain, picture }: Pick<PaintedSquare, 'terrain' | 'picture'>) => file(`${terrain}-${picture}`)
/** Plain ground that melts two squares of a terrain into one: `across` for neighbors side by side, `level` for one above the other. */
export const seamOf = (terrain: Terrain, way: 'across' | 'level') => file(`${terrain}-${way}`)
export const homeOf = (paint: Paint) => file(`home-${paint}`)

export const artFiles: readonly string[] = [
  ...terrains.flatMap(terrain => [
    ...Array.from({ length: pictureCounts[terrain] }, (_, picture) => pictureOf({ terrain, picture })),
    seamOf(terrain, 'across'),
    seamOf(terrain, 'level'),
  ]),
  ...paints.map(homeOf),
]

/** Kept for as long as the page is open. A picture that is still in memory shows in the same frame in which it is used. */
const kept: HTMLImageElement[] = []

/** A picture that cannot be read leaves its square empty, and the game goes on. */
export async function loadArt() {
  await Promise.allSettled(artFiles.map(source => {
    const image = new Image()
    image.src = source
    kept.push(image)
    return image.decode()
  }))
}
