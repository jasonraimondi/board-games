import { bonuses, createIsland, legalPlacements, place, regions, score } from './island.ts'
import type { Action, Island, Match, Placement, Player, Seat, Slot, Tile } from './types.ts'

const columnSize = 4

/** `tile` is the one to place. It is absent in the opening, when the seat only claims. */
export type ActiveTurn = { readonly seat: Seat; readonly tile?: Tile }
export type BonusOptions = { readonly centered?: boolean; readonly complete?: boolean }
/** `score` is the total: `land` plus the bonuses that are switched on. */
export type PlayerScore = {
  readonly seat: Seat
  readonly score: number
  readonly land: number
  readonly centered: number
  readonly complete: number
}
export type Result = {
  readonly scores: readonly PlayerScore[]
  readonly winners: readonly Seat[]
}

const deal = (deck: readonly Tile[]) => ({
  column: deck.slice(0, columnSize).sort((a, b) => a.number - b.number).map((tile): Slot => ({ tile })),
  deck: deck.slice(columnSize),
})

function claimSlot(column: readonly Slot[], index: number, seat: Seat): readonly Slot[] {
  const slot = column[index]
  if (!slot || slot.claimedBy !== undefined) throw new Error(`Slot ${index} is not open to claim`)
  return column.map(other => other === slot ? { ...slot, claimedBy: seat } : other)
}

const isClaimed = (slot: Slot) => slot.claimedBy !== undefined

function beginRound(match: Match, current: readonly Slot[]): Match {
  const { column, deck } = deal(match.deck)
  return { ...match, phase: { kind: 'playing', slot: current.findIndex(isClaimed) }, current, next: column, deck }
}

function settle(player: Player, tile: Tile, placement: Placement | undefined): Player {
  if (placement) return { ...player, island: place(player.island, tile, placement) }
  if (legalPlacements(player.island, tile).length > 0) throw new Error(`Tile ${tile.number} must be placed`)
  return { ...player, discards: player.discards + 1 }
}

export function start(deck: readonly Tile[], pawns: readonly Seat[], size: Island['size']): Match {
  const first = deal(deck)
  const seats = [...new Set(pawns)].sort((a, b) => a - b)
  return {
    phase: { kind: 'opening', pawns },
    players: seats.map(seat => ({ seat, island: createIsland(size), discards: 0 })),
    current: first.column,
    next: [],
    deck: first.deck,
  }
}

export function turnOf({ phase, current }: Match): ActiveTurn | undefined {
  if (phase.kind === 'over') return undefined
  if (phase.kind === 'opening') {
    const [seat] = phase.pawns
    return seat === undefined ? undefined : { seat }
  }
  const slot = current[phase.slot]
  return slot?.claimedBy === undefined ? undefined : { seat: slot.claimedBy, tile: slot.tile }
}

/** A pawn's next unplayed tile. A two-pawn seat can still claim an earlier one during the opening, so it has none yet. */
export function tileToPlace({ phase, current }: Match, seat: Seat): Tile | undefined {
  if (phase.kind !== 'playing') return undefined
  return current.find((slot, index) => index >= phase.slot && slot.claimedBy === seat)?.tile
}

export function act(match: Match, action: Action): Match {
  const active = turnOf(match)
  if (match.phase.kind === 'opening' && action.kind === 'claim' && active) {
    const current = claimSlot(match.current, action.slot, active.seat)
    const pawns = match.phase.pawns.slice(1)
    return pawns.length > 0 ? { ...match, phase: { kind: 'opening', pawns }, current } : beginRound(match, current)
  }
  if (match.phase.kind === 'playing' && action.kind === 'turn' && active?.tile) {
    return takeTurn(match, match.phase.slot, active.seat, active.tile, action)
  }
  throw new Error(`Cannot ${action.kind} while the match is ${match.phase.kind}`)
}

function takeTurn(
  match: Match, slot: number, seat: Seat, tile: Tile, { placement, claim }: Extract<Action, { kind: 'turn' }>,
): Match {
  if (claim === undefined && match.next.length > 0) throw new Error('A turn must claim a tile in the next column')
  const players = match.players.map(player => player.seat === seat ? settle(player, tile, placement) : player)
  const next = claim === undefined ? match.next : claimSlot(match.next, claim, seat)
  const moved = { ...match, players, next }

  const following = match.current.findIndex((other, index) => index > slot && isClaimed(other))
  if (following >= 0) return { ...moved, phase: { kind: 'playing', slot: following } }
  if (next.length > 0) return beginRound(moved, next)
  return { ...moved, phase: { kind: 'over' } }
}

export function result(match: Match, { centered = false, complete = false }: BonusOptions = {}): Result {
  const standings = match.players.map(({ seat, island }) => {
    const earned = bonuses(island)
    const land = score(island)
    const bonus = { centered: centered ? earned.centered : 0, complete: complete ? earned.complete : 0 }
    const found = regions(island)
    return {
      seat,
      score: land + bonus.centered + bonus.complete,
      land,
      ...bonus,
      largest: Math.max(0, ...found.map(region => region.squares)),
      stars: found.reduce((total, region) => total + region.stars, 0),
    }
  })
  const [best] = [...standings].sort((a, b) => b.score - a.score || b.largest - a.largest || b.stars - a.stars)
  return {
    scores: standings.map(({ largest: _largest, stars: _stars, ...score }) => score),
    winners: standings
      .filter(({ score, largest, stars }) => score === best?.score && largest === best.largest && stars === best.stars)
      .map(({ seat }) => seat),
  }
}
