import { arcadeColors } from '../src/colors.ts'

if (arcadeColors.size === 0) {
  console.error('src/colors.ts has no Piece numbers yet. Read them on Board and fill in arcadeColors.')
  process.exit(1)
}
