import test from 'node:test'
import assert from 'node:assert/strict'
import { Board } from '@board.fun/web-sdk'
import { cancelAll, createApp, nextAlarm, type App } from '../src/app.ts'
import { arcadeColors, type GlyphColors } from '../src/colors.ts'
import type { Change } from '../src/changes.ts'
import { fromBoard, piecesOn } from '../src/contacts.ts'
import { playFrame } from '../src/frame.ts'
import { trayGuide, turnGuide } from '../src/guide.ts'
import { draftSlots, homes, seatAreas, slotUnder } from '../src/layout.ts'
import { start, turnOf } from '../src/match.ts'
import { createPlan } from '../src/plan.ts'
import { claimedTiles } from '../src/table.ts'
import { tiles } from '../src/tiles.ts'
import type { Seat } from '../src/types.ts'

type Spot = readonly [x: number, y: number]
type Raw = { readonly id: number; readonly g: number; readonly at: Spot }

const boardTouch = { postMessage() {}, onmessage(_event: { data: string }) {} }
Object.assign(globalThis, { window: { BoardSDK: {}, boardTouch } })

const home: Record<Seat, Spot> = { 0: [164, 68], 1: [1690, 68], 2: [164, 1012], 3: [1756, 1012] }
const corner: Record<Seat, Spot> = { 0: [492, 276], 1: [1428, 276], 2: [492, 804], 3: [1428, 804] }
/** The middle of each open tile in the opening. */
const row: readonly Spot[] = [[856, 252], [856, 444], [856, 636], [856, 828]]
const next: readonly Spot[] = [[1064, 252], [1064, 444], [1064, 636], [1064, 828]]
/** Made-up numbers. Two Pieces of each color, as in the set. */
const colors: GlyphColors = new Map([
  [31, 'purple'], [51, 'purple'], [7, 'orange'], [22, 'orange'], [32, 'pink'], [23, 'pink'], [33, 'yellow'], [41, 'yellow'],
])
const newApp = (match?: App['match']) => createApp(match, createPlan(), colors)

const arcade: Spot = [1060, 706]
const fingers: Spot = [860, 706]
const startButton: Spot = [1004, 1008]

/** The SDK remembers contacts for the whole file, so each table is cleared before the next one. */
let clearTable = () => {}

/** Sends what Board's own bridge sends, 60 times a second, through the SDK and into the game. */
function board(app: App = newApp()) {
  clearTable()
  let now = 10_000
  const down = new Map<number, Raw & { phase: number }>()
  const lifted: (Raw & { phase: number })[] = []
  const changes: Change[] = []
  const listen: Parameters<typeof Board.input.subscribe>[0] = contacts => {
    const played = playFrame(app, { contacts: fromBoard(contacts), found: piecesOn(contacts) }, { now, random: () => 0.5 })
    app = played.app
    changes.push(...played.changes)
  }
  Board.input.subscribe(listen)
  const frame = () => {
    const c = [...down.values(), ...lifted.splice(0)].map(({ id, g, at: [x, y], phase }) => ({ id, g, x, y, o: 0, p: phase, touched: 1 }))
    boardTouch.onmessage({ data: JSON.stringify({ c }) })
    for (const contact of down.values()) contact.phase = 5
  }
  const put = (g: number, at: Spot, id = 100 + g) => down.set(id, { id, g, at, phase: down.has(id) ? 2 : 1 })
  const lift = (g: number, id = 100 + g, phase = 3) => {
    const contact = down.get(id)
    if (contact) lifted.push({ ...contact, phase })
    down.delete(id)
  }
  clearTable = () => {
    for (const { id, g } of [...down.values()]) lift(g, id)
    frame()
    Board.input.unsubscribe(listen)
  }
  const table = {
    put, lift, frame, changes,
    get app() { return app },
    get now() { return now },
    get owners() { return [...app.pieces.owners].sort(([a], [b]) => a - b) },
    get claim() { return app.plan.claim },
    get pawns() { return app.match?.phase.kind === 'opening' ? app.match.phase.pawns : undefined },
    wait(ms: number) {
      for (const end = now + ms; now < end;) {
        now = Math.min(end, now + 16)
        frame()
      }
    },
    /** Board sends nothing, and only the game's alarm rings. */
    silence(ms: number) {
      for (const end = now + ms; now < end;) {
        now = Math.min(end, nextAlarm(app, now) ?? end)
        app = playFrame(app, { contacts: [] }, { now, random: () => 0.5 }).app
      }
    },
    tap(at: Spot) {
      put(0, at, 1)
      frame()
      lift(0, 1)
      frame()
    },
    pause() { app = cancelAll(app, now) },
  }
  return table
}

/** Indigo and Amber are about to pick in the opening. Their Pieces, 23 and 22, wait at home. */
function playing(pawns: readonly Seat[] = [2, 1]) {
  const app = newApp(start(tiles, pawns, 5))
  const owners = new Map<Seat, number>([[1, 22], [2, 23]])
  const table = board({ ...app, setup: { ...app.setup, pickWith: 'pieces' }, pieces: { ...app.pieces, owners } })
  table.put(23, home[2])
  table.put(22, home[1])
  table.wait(620)
  table.changes.length = 0
  return table
}

test('each player gets the first free Piece that stands still in their corner, and that seats them', () => {
  const table = board()
  table.tap(arcade)
  table.put(31, home[0])
  table.wait(590)
  assert.deepEqual(table.owners, [])
  table.wait(40)
  assert.deepEqual(table.owners, [[0, 31]])
  table.put(7, corner[3])
  table.wait(640)
  assert.deepEqual(table.owners, [[0, 31], [3, 7]])
  assert.deepEqual(table.app.setup.seats, [0, 3])
  assert.deepEqual(table.changes.filter(({ kind }) => kind === 'took'), [{ kind: 'took', seat: 0 }, { kind: 'took', seat: 3 }])
})

test('a Piece put in another corner takes its player along, also when two players change places', () => {
  const table = board()
  table.tap(arcade)
  table.put(31, home[0])
  table.put(7, home[3])
  table.wait(700)
  table.lift(31)
  table.wait(100)
  table.put(31, home[1])
  table.wait(700)
  assert.deepEqual(table.owners, [[1, 31], [3, 7]])
  assert.deepEqual(table.app.setup.seats, [1, 3])
  table.lift(31)
  table.lift(7)
  table.wait(300)
  table.put(31, home[3])
  table.put(7, home[1])
  table.wait(700)
  assert.deepEqual(table.owners, [[1, 7], [3, 31]])
  assert.deepEqual(table.app.setup.seats, [1, 3])
  assert.deepEqual([...table.app.colors].sort(), [[1, 'orange'], [3, 'purple']])
})

test('the eight Arcade Pieces have the colors that were read on Board', () => {
  assert.equal(arcadeColors.size, 8)
  const colorsOf = [1, 2, 3, 4, 5, 6, 7, 8].map(glyph => arcadeColors.get(glyph))
  assert.deepEqual(colorsOf, ['yellow', 'purple', 'orange', 'pink', 'pink', 'yellow', 'purple', 'orange'])
})

test('a player has the color and the name of their Piece', () => {
  const table = board()
  table.tap(arcade)
  assert.equal(table.app.colors.size, 0)
  table.put(41, home[0])
  table.put(51, home[2])
  table.wait(700)
  assert.deepEqual([...table.app.colors], [[0, 'yellow'], [2, 'purple']])
  table.tap(startButton)
  table.wait(400)
  const match = table.app.match!
  const seat = turnOf(match)!.seat
  assert.equal(turnGuide({ ...table.app, match })?.title, seat === 0 ? 'Yellow' : 'Purple')
  assert.equal(trayGuide({ ...table.app, match }, seat === 0 ? 2 : 0).heading, seat === 0 ? 'Purple' : 'Yellow')
})

test('a second Piece of the same color is refused, and becomes welcome when the first player leaves', () => {
  const table = board()
  table.tap(arcade)
  table.put(31, home[0])
  table.wait(700)
  table.put(51, home[1])
  table.wait(4000)
  assert.deepEqual(table.owners, [[0, 31]])
  assert.deepEqual(table.app.setup.seats, [0])
  assert.deepEqual(table.app.strays, [{ seat: 1, x: 1690, y: 68, advice: 'taken', color: 'purple' }])
  table.lift(31)
  table.wait(1100)
  table.tap(corner[0])
  table.wait(16)
  assert.deepEqual(table.owners, [[1, 51]])
  assert.deepEqual(table.app.strays, [])
})

test('a Piece that is not in the table is refused, and with an empty table every Piece is', () => {
  const table = board()
  table.tap(arcade)
  table.put(99, home[2])
  table.wait(700)
  assert.deepEqual(table.owners, [])
  assert.deepEqual(table.app.strays, [{ seat: 2, x: 164, y: 1012, advice: 'unknown' }])
  const empty = board(createApp(undefined, createPlan(), new Map()))
  empty.tap(arcade)
  empty.put(31, home[2])
  empty.wait(700)
  assert.deepEqual([empty.owners, empty.app.strays[0]?.advice], [[], 'unknown'])
})

test('a player who sits down with a finger gets a free color, and gives it up for a Piece of that color', () => {
  const table = board()
  table.tap(arcade)
  table.tap(corner[0])
  table.tap(corner[3])
  assert.deepEqual([...table.app.colors], [[0, 'purple'], [3, 'orange']])
  table.put(31, home[1])
  table.wait(700)
  assert.deepEqual([...table.app.colors].sort(), [[0, 'pink'], [1, 'purple'], [3, 'orange']])
  table.put(41, home[0])
  table.wait(700)
  assert.equal(table.app.colors.get(0), 'yellow')
})

test('during a match a new Piece of the own color or of a free color is taken, and a color in use is refused', () => {
  const table = playing()
  assert.deepEqual([...table.app.colors].sort(), [[1, 'orange'], [2, 'pink']])
  table.lift(23)
  table.wait(3100)
  assert.equal(table.app.colors.get(2), 'pink', 'the color stays while the Piece is away')
  table.put(7, home[2])
  table.wait(700)
  assert.deepEqual(table.app.strays, [{ seat: 2, x: 164, y: 1012, advice: 'taken', color: 'orange' }])
  table.lift(7)
  table.put(32, home[2])
  table.wait(700)
  assert.deepEqual([table.app.strays, table.app.colors.get(2)], [[], 'pink'])
  table.lift(32)
  table.wait(3100)
  table.put(41, home[2])
  table.wait(700)
  assert.deepEqual([table.owners, table.app.colors.get(2)], [[[1, 22], [2, 41]], 'yellow'])
})

test('with fingers every seat keeps its own name', () => {
  const table = board(newApp(start(tiles, [2, 1], 5)))
  table.put(23, home[2])
  table.wait(700)
  assert.equal(table.app.colors.size, 0)
  assert.equal(turnGuide({ ...table.app, match: table.app.match! })?.title, 'Indigo')
})

test('the hand that brings or takes a Piece does not tap the corner', () => {
  const table = board()
  table.tap(arcade)
  table.put(31, home[2])
  table.wait(700)
  table.tap(corner[2])
  table.lift(31)
  table.wait(500)
  table.tap(corner[2])
  assert.deepEqual(table.app.setup.seats, [2])
  table.wait(1000)
  table.tap(corner[2])
  assert.deepEqual(table.app.setup.seats, [])
  assert.deepEqual(table.owners, [])
})

test('Fingers ignores every Piece, and going back to it forgets them', () => {
  const table = board()
  table.put(31, home[2])
  table.wait(2000)
  assert.deepEqual(table.owners, [])
  assert.equal(table.app.pieces.seen.size, 0)
  table.tap(arcade)
  table.wait(700)
  assert.deepEqual(table.owners, [[2, 31]])
  table.tap(fingers)
  table.wait(700)
  assert.deepEqual(table.owners, [])
})

test('a seat that starts without a Piece picks with a finger', () => {
  const table = board()
  table.tap(arcade)
  table.tap(corner[0])
  table.tap(corner[3])
  table.tap(startButton)
  table.wait(400)
  table.tap(row[1]!)
  assert.equal(table.claim?.slot, 1)
})

test('a Piece picks after standing on one tile for 0.8 seconds, and the turn ends 2 seconds later', () => {
  const table = playing()
  table.put(23, [856, 500])
  table.wait(16)
  assert.equal(table.app.pieces.aim?.slot, 1)
  table.wait(784)
  assert.equal(table.claim, undefined)
  table.wait(16)
  assert.deepEqual(table.claim, { seat: 2, slot: 1 })
  assert.deepEqual(table.changes, [{ kind: 'aimed', seat: 2 }, { kind: 'claimed', seat: 2, slot: 1 }])
  table.wait(1984)
  assert.deepEqual(table.pawns, [2, 1])
  table.wait(16)
  assert.deepEqual(table.pawns, [1])
})

test('a Piece at rest still picks when Board sends no more frames', () => {
  const table = playing()
  table.put(23, row[2]!)
  table.wait(16)
  table.silence(800)
  assert.deepEqual(table.claim, { seat: 2, slot: 2 })
  table.silence(2000)
  assert.deepEqual(table.pawns, [1])
})

test('a Piece that slides along the row aims but does not pick', () => {
  const table = playing()
  for (let y = 230; y <= 840; y += 4) {
    table.put(23, [856, y])
    table.wait(16)
  }
  assert.equal(table.claim, undefined)
  assert.equal(table.app.pieces.aim?.slot, 3)
})

test('a small shake does not start the time again', () => {
  const table = playing()
  for (let step = 0; step < 52; step++) {
    table.put(23, [856 + (step % 2) * 10, 456 - (step % 3) * 6])
    table.wait(16)
  }
  assert.deepEqual(table.claim, { seat: 2, slot: 1 })
})

test('moving the Piece to another tile changes the pick, and the turn does not end on the way', () => {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(816)
  table.wait(1900)
  table.put(23, row[3]!)
  table.wait(790)
  assert.deepEqual([table.claim, table.pawns], [{ seat: 2, slot: 1 }, [2, 1]])
  table.wait(26)
  assert.deepEqual([table.claim, table.pawns], [{ seat: 2, slot: 3 }, [2, 1]])
  table.wait(2000)
  assert.deepEqual(table.pawns, [1])
})

test('taking the Piece home after the pick keeps the pick', () => {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(816)
  table.lift(23)
  table.wait(300)
  table.put(23, home[2])
  table.wait(1720)
  assert.deepEqual(table.pawns, [1])
  assert.equal(table.app.match?.current[1]?.claimedBy, 2)
})

test('the Piece of another player and an unknown Piece never pick, and only the unknown one is told so', () => {
  const table = playing()
  table.put(22, row[0]!)
  table.put(40, row[2]!)
  table.wait(5000)
  assert.equal(table.claim, undefined)
  assert.deepEqual(table.app.strays, [{ x: 856, y: 636, advice: 'stranger' }])
})

test('a hand never picks while the player has a Piece, near the Piece or away from it', () => {
  const table = playing()
  table.put(23, [856, 540])
  table.put(0, [900, 470], 1)
  table.wait(100)
  table.lift(0, 1)
  table.lift(23)
  table.wait(100)
  assert.equal(table.claim, undefined)
  assert.equal(table.app.plan.earlyPicks, 0, 'a hand on the Piece is not answered')
  table.tap(row[3]!)
  assert.equal(table.claim, undefined)
  assert.equal(table.app.plan.earlyPicks, 1, 'a tap elsewhere points back to the Piece')
})

test('a lifted Piece does not pick, and starts again when it comes back', () => {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(700)
  table.lift(23)
  table.wait(400)
  assert.equal(table.claim, undefined)
  assert.equal(table.app.pieces.aim, undefined)
  table.put(23, row[1]!)
  table.wait(784)
  assert.equal(table.claim, undefined)
  table.wait(32)
  assert.deepEqual(table.claim, { seat: 2, slot: 1 })
})

test('a flicker of the sensor does not restart the time, but a lost Piece never picks', () => {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(720)
  table.lift(23, 123, 4)
  table.wait(160)
  assert.equal(table.claim, undefined)
  table.put(23, row[1]!, 300)
  table.wait(16)
  assert.deepEqual(table.claim, { seat: 2, slot: 1 })
})

test('after 3 seconds without the Piece a finger picks, and the table says so', () => {
  const table = playing()
  const hint = () => turnGuide({ ...table.app, match: table.app.match! })?.hint
  assert.equal(hint(), 'Put your Piece on it')
  table.lift(23)
  table.wait(2900)
  table.tap(row[0]!)
  assert.equal(table.claim, undefined)
  table.wait(200)
  assert.equal(hint(), 'Use a Piece or a finger')
  table.tap(row[0]!)
  assert.deepEqual(table.claim, { seat: 2, slot: 0 })
})

test('a new Piece in the home of a player whose Piece is gone becomes theirs', () => {
  const table = playing()
  table.put(41, [100, 1000])
  table.wait(1000)
  assert.deepEqual(table.owners, [[1, 22], [2, 23]])
  table.lift(23)
  table.wait(3200)
  assert.deepEqual(table.owners, [[1, 22], [2, 41]])
})

/** Drags the tile of Indigo or Amber from the tray, by default to the square beside their lighthouse. */
function placeTile(table: ReturnType<typeof playing>, seat: 1 | 2, to: Spot = seat === 2 ? [564, 864] : [1356, 216]) {
  const from: Spot = seat === 2 ? [84, 688] : [1836, 392]
  for (const at of [from, to]) {
    table.put(0, at, 1)
    table.frame()
  }
  table.lift(0, 1)
  table.wait(16)
}

/** Indigo has picked tile 2 and Amber tile 3, and their Pieces stand there. The first round begins with Indigo. */
function standing() {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(816 + 2000)
  table.put(22, row[2]!)
  table.wait(816 + 2000)
  assert.deepEqual(table.app.match?.phase, { kind: 'playing', slot: 1 })
  table.wait(400)
  return table
}

test('Pieces stay on their tiles for whole rounds, and each moves straight from its old tile to a new one', () => {
  const table = standing()
  const guide = () => turnGuide({ ...table.app, match: table.app.match! })
  const picks = () => table.app.match!.next.map(({ claimedBy }) => claimedBy)
  assert.deepEqual([guide()?.title, guide()?.action], ['Pink', 'Picks next'])
  table.wait(5000)
  assert.deepEqual([table.claim, table.app.strays], [undefined, []])
  placeTile(table, 2)
  assert.deepEqual([guide()?.hint, trayGuide({ ...table.app, match: table.app.match! }, 2).say], ['Move your Piece to it', 'Move your Piece to a new tile'])
  table.wait(5000)
  assert.equal(table.claim, undefined, 'the Piece on the old tile does not pick')
  table.put(23, next[3]!)
  table.wait(832 + 2000)
  assert.deepEqual(picks(), [undefined, undefined, undefined, 2])
  placeTile(table, 1)
  table.put(22, next[0]!)
  table.wait(832 + 2000)
  const match = table.app.match!
  assert.deepEqual(match.phase, { kind: 'playing', slot: 0 })
  assert.deepEqual(match.current.map(({ claimedBy }) => claimedBy), [1, undefined, undefined, 2])
  assert.deepEqual(claimedTiles(match, 1).map(({ area }) => [area.x, area.y]), [[976, 208]], 'under the Piece that stands there')
  table.wait(5000)
  assert.deepEqual([table.claim, table.app.strays, picks()], [undefined, [], [undefined, undefined, undefined, undefined]])
  placeTile(table, 1, [1644, 216])
  table.put(22, row[2]!)
  table.wait(832)
  assert.deepEqual(table.claim, { seat: 1, slot: 2 }, 'the second round opens on the other side')
})

test('a standing Piece never picks by itself, when it flickers, is nudged or its neighbor moves', () => {
  const table = standing()
  placeTile(table, 2)
  for (let step = 0; step < 40; step++) {
    const [x, y] = row[1]!
    if (step % 4 === 0) table.lift(23, 123, 4)
    else table.put(23, [x + (step % 3) * 12, y - (step % 5) * 8])
    if (step % 7 === 0) table.lift(22, 122, 4)
    else table.put(22, [row[2]![0] - (step % 4) * 9, row[2]![1]])
    table.wait(150)
  }
  assert.equal(table.claim, undefined)
  assert.deepEqual(table.app.match?.phase, { kind: 'playing', slot: 1 })
})

test('a Piece lifted or knocked away before its turn leaves the order alone, and its tile shows where it belongs', () => {
  const table = standing()
  table.lift(22)
  table.wait(190)
  assert.deepEqual(table.app.strays, [])
  table.wait(100)
  const gap = { seat: 1, x: 856, y: 636, advice: 'gap' }
  assert.deepEqual(table.app.strays, [gap])
  table.put(22, next[2]!)
  table.wait(700)
  assert.deepEqual(table.app.strays, [gap])
  assert.equal(table.app.match?.current[2]?.claimedBy, 1)
  table.put(22, row[2]!)
  table.wait(700)
  assert.deepEqual(table.app.strays, [])
  table.lift(22)
  table.wait(3100)
  assert.deepEqual(table.app.strays, [], 'a Piece that was put away is not asked for')
})

test('a Piece moved to its new tile before the own tile is placed picks it as soon as that is done', () => {
  const table = standing()
  table.put(23, next[1]!)
  table.wait(3000)
  assert.equal(table.claim, undefined)
  placeTile(table, 2)
  table.wait(832)
  assert.deepEqual(table.claim, { seat: 2, slot: 1 })
})

test('a player without a Piece picks with a finger between Pieces that stand on the row', () => {
  const table = playing([2, 2, 1, 1])
  table.put(23, row[0]!)
  table.wait(816 + 2000)
  table.put(32, row[2]!)
  table.wait(816 + 2000)
  assert.deepEqual(table.pawns, [1, 1])
  table.lift(22)
  table.wait(3300)
  table.tap(row[1]!)
  assert.deepEqual(table.claim, { seat: 1, slot: 1 })
  table.tap(row[3]!)
  assert.deepEqual(table.claim, { seat: 1, slot: 3 })
})

test('with two players both Pieces of a color play, and each stays on its own tile', () => {
  const table = playing([2, 1, 2, 1])
  const place = (glyph: number, spot: Spot) => {
    table.put(glyph, spot)
    table.wait(832 + 2000)
  }
  place(23, row[0]!)
  place(22, row[1]!)
  place(32, row[2]!)
  place(7, row[3]!)
  assert.deepEqual(table.app.match?.current.map(({ claimedBy }) => claimedBy), [2, 1, 2, 1])
  assert.deepEqual(table.app.strays, [])
  placeTile(table, 2)
  table.wait(3000)
  assert.equal(table.claim, undefined)
  place(23, next[1]!)
  assert.equal(table.app.match?.next[1]?.claimedBy, 2)
  assert.deepEqual([table.app.match?.phase, table.app.strays], [{ kind: 'playing', slot: 1 }, []])
})

test('with two players one Piece each is enough: it moves on, and the screen keeps the first tile', () => {
  const table = playing([2, 2, 1, 1])
  table.put(23, row[0]!)
  table.wait(832 + 2000)
  table.wait(3000)
  assert.equal(table.claim, undefined)
  table.put(23, row[1]!)
  table.wait(832 + 2000)
  assert.deepEqual(table.app.match?.current.map(({ claimedBy }) => claimedBy), [2, 2, undefined, undefined])
  table.wait(1000)
  assert.deepEqual(table.app.strays, [])
})

test('in the last round no Piece is asked for, and none does anything', () => {
  const { match } = standing().app
  const app = newApp({ ...match!, next: [], deck: [] })
  const owners = new Map<Seat, number>([[1, 22], [2, 23]])
  const table = board({ ...app, setup: { ...app.setup, pickWith: 'pieces' }, pieces: { ...app.pieces, owners } })
  table.put(22, [600, 640])
  table.put(23, next[0]!)
  table.wait(5000)
  assert.deepEqual([table.claim, table.app.strays], [undefined, []])
})

test('a Piece put down before its turn has to be lifted, and then picks the same tile', () => {
  const table = playing()
  table.put(22, row[3]!)
  table.wait(300)
  table.put(23, row[0]!)
  table.wait(816 + 2000)
  assert.deepEqual(table.pawns, [1])
  table.wait(3000)
  assert.equal(table.claim, undefined)
  table.lift(22)
  table.wait(1050)
  table.put(22, row[3]!)
  table.wait(832)
  assert.deepEqual(table.claim, { seat: 1, slot: 3 })
})

test('a pause does not turn a standing Piece into a pick', () => {
  const table = playing()
  table.put(23, row[1]!)
  table.wait(400)
  table.pause()
  table.wait(5000)
  assert.equal(table.claim, undefined)
})

test('in a round a Piece picks only after the own tile is placed by finger', () => {
  const table = playing()
  table.put(23, row[0]!)
  table.wait(2850)
  table.put(23, home[2])
  table.put(22, row[1]!)
  table.wait(2850)
  table.put(22, home[1])
  assert.deepEqual(table.app.match?.phase, { kind: 'playing', slot: 0 })
  table.wait(16)
  table.put(23, next[3]!)
  table.wait(3000)
  assert.equal(table.claim, undefined)
  table.put(23, home[2])
  table.put(0, [84, 688], 1)
  table.frame()
  table.put(0, [564, 864], 1)
  table.frame()
  table.lift(0, 1)
  table.wait(16)
  table.put(23, next[3]!)
  table.wait(832)
  assert.deepEqual(table.claim, { seat: 2, slot: 3 })
})

for (const pickWith of ['fingers', 'pieces'] as const) {
  test(`with ${pickWith}, another player drags and places during a pick, and neither disturbs the other`, () => {
    const app = newApp(start(tiles, [2, 1], 5))
    const owners = pickWith === 'pieces' ? new Map<Seat, number>([[1, 22], [2, 23]]) : app.pieces.owners
    const table = board({ ...app, setup: { ...app.setup, pickWith }, pieces: { ...app.pieces, owners } })
    const pick = (glyph: number, spot: Spot, seat: Seat) => {
      if (pickWith === 'fingers') return table.tap(spot)
      table.put(glyph, spot)
      table.wait(816)
      table.put(glyph, home[seat])
    }
    table.put(23, home[2])
    table.put(22, home[1])
    table.wait(620)
    pick(23, row[0]!, 2)
    table.wait(2400)
    pick(22, row[1]!, 1)
    table.wait(2400)
    assert.deepEqual(table.app.match?.phase, { kind: 'playing', slot: 0 })

    table.put(0, [84, 688], 1)
    table.frame()
    table.put(0, [564, 864], 1)
    table.frame()
    table.lift(0, 1)
    table.wait(16)
    table.put(0, [1836, 392], 2)
    table.frame()
    table.put(0, [1500, 300], 2)
    table.wait(16)
    pick(23, next[3]!, 2)
    assert.deepEqual(table.claim, { seat: 2, slot: 3 })
    assert.equal(table.app.plan.touches.size, 1, 'Amber still holds the tile')
    const { endsAt } = table.app.settling!
    table.put(0, [1356, 216], 2)
    table.wait(16)
    table.lift(0, 2)
    table.wait(100)
    assert.deepEqual(table.app.plan.previews.get(1)?.placement, { at: { x: 1, y: 0 }, turn: 0 })
    assert.equal(table.app.settling?.endsAt, endsAt, 'the time to change the pick goes on')
    table.wait(endsAt - table.now)
    assert.deepEqual(table.app.match?.phase, { kind: 'playing', slot: 1 })
    assert.deepEqual(table.app.plan.previews.get(1)?.placement, { at: { x: 1, y: 0 }, turn: 0 })
    table.wait(400)
    pick(22, next[2]!, 1)
    assert.deepEqual(table.claim, { seat: 1, slot: 2 })
  })
}

test('a tile reaches 84 pixels up and down and 104 to each side, and the gaps belong to no tile', () => {
  assert.equal(slotUnder(draftSlots.right, { x: 1064, y: 444 + 84 }), 1)
  assert.equal(slotUnder(draftSlots.right, { x: 1064, y: 444 + 96 }), undefined)
  assert.equal(slotUnder(draftSlots.right, { x: 1064, y: 444 + 108 }), 2)
  assert.equal(slotUnder(draftSlots.right, { x: 1064 - 104, y: 444 }), 1)
  assert.equal(slotUnder(draftSlots.right, { x: 1064 - 105, y: 444 }), undefined)
  assert.equal(slotUnder(draftSlots.left, { x: 959, y: 444 }), 1)
})

test('a Piece and the hand on it stay clear of Board\'s settings button in every home', () => {
  const button = { left: 1824, right: 1904, top: 16, bottom: 96 }
  const handReach = 110
  for (const { badge } of seatAreas) {
    const [x, y] = [badge.x + 44, badge.y + 44]
    const gapX = Math.max(button.left - x, x - button.right)
    const gapY = Math.max(button.top - y, y - button.bottom)
    assert.ok(Math.max(gapX, gapY) >= handReach + 20, `${x}, ${y}`)
  }
})

test('a Piece at home is never asked to leave, even over the edge of the island', () => {
  const table = playing()
  table.put(22, [1650, 68])
  table.wait(2000)
  assert.deepEqual(table.app.strays, [])
})

test('each home is at the table edge around the large pawn', () => {
  assert.deepEqual(homes, [
    { x: 0, y: 0, width: 232, height: 120 }, { x: 1574, y: 0, width: 232, height: 120 },
    { x: 0, y: 960, width: 232, height: 120 }, { x: 1688, y: 960, width: 232, height: 120 },
  ])
})
