import type { BonusOptions } from './match.ts'
import type { Island, Seat } from './types.ts'

export type Bonuses = Required<BonusOptions>
export type Setup = {
  readonly seats: readonly Seat[]
  readonly size: Island['size']
  readonly bonuses: Bonuses
  readonly pickWith: 'fingers' | 'pieces'
}

export const newSetup: Setup = { seats: [], size: 5, bonuses: { centered: false, complete: false }, pickWith: 'fingers' }

export const allowsLargeIslands = ({ seats }: Setup) => seats.length === 2

export const canStart = ({ seats }: Setup) => seats.length >= 2

export function toggleSeat(setup: Setup, seat: Seat): Setup {
  const seats = setup.seats.includes(seat)
    ? setup.seats.filter(other => other !== seat)
    : [...setup.seats, seat].sort((a, b) => a - b)
  return seatPlayers(setup, seats)
}

export const seatPlayers = (setup: Setup, seats: readonly Seat[]): Setup => chooseSize({ ...setup, seats }, setup.size)

export const chooseSize = (setup: Setup, size: Setup['size']): Setup =>
  ({ ...setup, size: allowsLargeIslands(setup) ? size : 5 })

export const toggleBonus = (setup: Setup, bonus: keyof Bonuses): Setup =>
  ({ ...setup, bonuses: { ...setup.bonuses, [bonus]: !setup.bonuses[bonus] } })
