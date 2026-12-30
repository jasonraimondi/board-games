export type Terrain = 'dunes' | 'palms' | 'lagoon' | 'meadow' | 'mangrove' | 'volcano'
export type Square = { readonly terrain: Terrain; readonly stars: 0 | 1 | 2 | 3 }
/** `picture` is one of the paintings of its terrain. It belongs to the printed tile, so it stays the same wherever the tile goes. */
export type PaintedSquare = Square & { readonly picture: number }
export type Tile = { readonly number: number; readonly squares: readonly [PaintedSquare, PaintedSquare] }

/** x grows east and y grows south from the start tile at 0,0. */
export type Cell = { readonly x: number; readonly y: number }
export type Turn = 0 | 1 | 2 | 3
/** `at` is where the tile's first square goes; `turn` points to the second, clockwise from east. */
export type Placement = { readonly at: Cell; readonly turn: Turn }
/** Keys are "x,y". The start tile has no terrain, so it has no entry. */
export type Island = { readonly size: 5 | 7; readonly squares: ReadonlyMap<string, PaintedSquare> }

export type Seat = 0 | 1 | 2 | 3
export type Slot = { readonly tile: Tile; readonly claimedBy?: Seat }
export type Player = { readonly seat: Seat; readonly island: Island; readonly discards: number }
export type Phase =
  | { readonly kind: 'opening'; readonly pawns: readonly Seat[] }
  | { readonly kind: 'playing'; readonly slot: number }
  | { readonly kind: 'over' }
export type Match = {
  readonly phase: Phase
  readonly players: readonly Player[]
  readonly current: readonly Slot[]
  readonly next: readonly Slot[]
  readonly deck: readonly Tile[]
}
export type Action =
  | { readonly kind: 'claim'; readonly slot: number }
  | { readonly kind: 'turn'; readonly placement?: Placement; readonly claim?: number }
