import test from 'node:test'
import assert from 'node:assert/strict'
import {
  cellToTable, contains, controls, doneArea, draftSlots, firstSquareCenter, isTurned, seatAreas, seats, squareSize, tableToCell,
  type IslandFrame, type Rect,
} from '../src/layout.ts'

const box = (x: number, y: number, width: number, height: number): Rect => ({ x, y, width, height })
const lone = { minX: 0, maxX: 0, minY: 0, maxY: 0 }
const overlap = (a: Rect, b: Rect) =>
  a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height

const settingsButton = box(1824, 16, 80, 80)

type Named = readonly (readonly [string, Rect])[]
const bothSides = (...names: (keyof typeof controls)[]): Named =>
  names.flatMap(name => [[`north ${name}`, controls[name].north], [`south ${name}`, controls[name].south]] as const)

const playing: Named = [
  ...seats.flatMap(seat => (['island', 'well', 'rotate', 'badge'] as const)
    .map(area => [`${area} ${seat}`, seatAreas[seat][area]] as const)),
  ...draftSlots.left.map((area, index) => [`left ${index}`, area] as const),
  ...draftSlots.right.map((area, index) => [`right ${index}`, area] as const),
  ...bothSides('newGame', 'soundInPlay'),
]
const screens: readonly Named[] = [
  playing,
  [
    ...seats.map(seat => [`seat ${seat}`, seatAreas[seat].island] as const),
    ...bothSides('pickWith', 'fingers', 'pieces', 'five', 'seven', 'centered', 'complete', 'start', 'sound', 'title'),
  ],
  [
    ...seats.flatMap(seat => (['island', 'tray', 'badge'] as const).map(area => [`${area} ${seat}`, seatAreas[seat][area]] as const)),
    ...bothSides('result', 'again', 'change', 'sound'),
  ],
]

test('trays and islands sit in the four corners', () => {
  assert.deepEqual(seatAreas.map(({ tray }) => tray), [
    box(24, 120, 192, 408), box(1704, 120, 192, 408), box(24, 552, 192, 408), box(1704, 552, 192, 408),
  ])
  assert.deepEqual(seatAreas.map(({ island }) => island), [
    box(240, 24, 504, 504), box(1176, 24, 504, 504), box(240, 552, 504, 504), box(1176, 552, 504, 504),
  ])
})

test('each tray runs from the center line out to its player', () => {
  const { name, well, rotate } = seatAreas[2]
  assert.deepEqual([name, well, rotate], [box(24, 552, 192, 40), box(32, 608, 176, 240), box(32, 864, 176, 88)])
  const north = seatAreas[1]
  assert.deepEqual([north.name, north.well, north.rotate], [
    box(1704, 488, 192, 40), box(1712, 232, 176, 240), box(1712, 128, 176, 88),
  ])
})

test('Done stands on free water next to the last tile, on the player\'s side when it can', () => {
  const land = { terrain: 'dunes', stars: 0 } as const
  const island = { size: 5, squares: new Map([['1,0', land]]) } as const
  const placement = { at: { x: 1, y: 1 }, turn: 0 } as const
  assert.deepEqual(doneArea(2, island, placement), box(492, 912, 144, 72))
  assert.deepEqual(doneArea(1, island, placement), box(1284, 96, 144, 72))
  assert.deepEqual(doneArea(3, { ...island, size: 7 }, placement), box(1372, 888, 168, 56))
})

test('Done never hides land, the tile or the edge of the window, even on a full island', () => {
  const land = { terrain: 'dunes', stars: 0 } as const
  const squares = new Map(Array.from({ length: 25 }, (_, index) => [`${index % 5},${Math.floor(index / 5)}`, land] as const)
    .filter(([key]) => !['0,0', '2,2', '3,2'].includes(key)))
  const area = doneArea(2, { size: 5, squares }, { at: { x: 2, y: 2 }, turn: 0 })
  assert.deepEqual([area.width, area.height], [144, 72])
  assert.equal(overlap(area, box(312, 624, 360, 360)), false)
  const { x, y, width, height } = seatAreas[2].island
  assert.ok(area.x >= x && area.y >= y && area.x + area.width <= x + width && area.y + area.height <= y + height)
})

test('each large pawn sits between its tray and its player', () => {
  assert.deepEqual(seatAreas.map(({ badge }) => badge), [box(120, 24, 88, 88), box(1646, 24, 88, 88), box(120, 968, 88, 88), box(1712, 968, 88, 88)])
})

test('the draft and the center strips fill the middle', () => {
  assert.deepEqual(draftSlots.left.map(({ x, y }) => [x, y]), [[768, 208], [768, 400], [768, 592], [768, 784]])
  assert.deepEqual(draftSlots.right.map(({ x, y }) => [x, y]), [[976, 208], [976, 400], [976, 592], [976, 784]])
  for (const { width, height } of [...draftSlots.left, ...draftSlots.right]) assert.deepEqual([width, height], [176, 88])
  assert.deepEqual(controls.strip, { north: box(768, 8, 384, 150), south: box(768, 922, 384, 150) })
})

test('Pieces fit side by side on every tile, and cover no button, island, tray or question', () => {
  const pieceWidth = 173
  const middles = [...draftSlots.left, ...draftSlots.right].map(({ x, y }) => ({ x: x + 88, y: y + 44 }))
  const covered = middles.map(({ x, y }) => box(x - pieceWidth / 2, y - pieceWidth / 2, pieceWidth, pieceWidth))
  for (const [index, a] of middles.entries()) {
    for (const b of middles.slice(index + 1)) assert.ok(Math.hypot(a.x - b.x, a.y - b.y) - pieceWidth >= 19)
  }
  const others = [
    ...seatAreas.flatMap(({ tray, island }) => [tray, island]),
    ...(['strip', 'question', 'newGame', 'soundInPlay'] as const).flatMap(name => [controls[name].north, controls[name].south]),
  ]
  for (const piece of covered) for (const other of others) assert.equal(overlap(piece, other), false)
})

test('no tappable area overlaps another, the settings button or the table edge', () => {
  assert.deepEqual(screens.map(areas => areas.length), [28, 24, 20])
  for (const areas of screens) {
    for (const [index, [name, area]] of areas.entries()) {
      assert.ok(area.x >= 0 && area.y >= 0 && area.x + area.width <= 1920 && area.y + area.height <= 1080, name)
      assert.equal(overlap(area, settingsButton), false, `${name} and settings`)
      for (const [other, otherArea] of areas.slice(index + 1)) {
        if (name === 'island 1' && other === 'badge 1') continue
        assert.equal(overlap(area, otherArea), false, `${name} and ${other}`)
      }
    }
  }
  for (const { tray } of seatAreas) assert.equal(overlap(tray, settingsButton), false)
})

test('the north-east badge reaches over the island window, but not over a finished 5×5 island', () => {
  const finishedRight = 1428 + 2.5 * 72
  assert.equal(finishedRight, 1608)
  assert.ok(seatAreas[1].badge.x >= finishedRight)
})

test('a lone start tile is in the middle of each island window', () => {
  const centers = seats.map(seat => cellToTable({ seat, size: 5, bounds: lone }, { x: 0, y: 0 }))
  assert.deepEqual(centers, [{ x: 492, y: 276 }, { x: 1428, y: 276 }, { x: 492, y: 804 }, { x: 1428, y: 804 }])
})

test('north seats see their island turned 180 degrees', () => {
  assert.deepEqual(seats.map(isTurned), [true, true, false, false])
  const southEastOf = { x: 1, y: 2 }
  assert.deepEqual(cellToTable({ seat: 2, size: 5, bounds: lone }, southEastOf), { x: 564, y: 948 })
  assert.deepEqual(cellToTable({ seat: 0, size: 5, bounds: lone }, southEastOf), { x: 420, y: 132 })
  assert.deepEqual(cellToTable({ seat: 3, size: 7, bounds: lone }, southEastOf), { x: 1484, y: 916 })
  assert.deepEqual(cellToTable({ seat: 1, size: 7, bounds: lone }, southEastOf), { x: 1372, y: 164 })
})

test('the window follows the middle of the island, by half squares when it is even', () => {
  const bounds = { minX: 0, maxX: 3, minY: -2, maxY: 0 }
  assert.deepEqual(cellToTable({ seat: 2, size: 5, bounds }, { x: 0, y: 0 }), { x: 384, y: 876 })
  assert.deepEqual(cellToTable({ seat: 0, size: 5, bounds }, { x: 0, y: 0 }), { x: 600, y: 204 })
})

test('a square owns every pixel up to its edges', () => {
  const south: IslandFrame = { seat: 2, size: 5, bounds: lone }
  assert.deepEqual(tableToCell(south, { x: 457, y: 839 }), { x: 0, y: 0 })
  assert.deepEqual(tableToCell(south, { x: 455, y: 841 }), { x: -1, y: 1 })
  const north: IslandFrame = { seat: 0, size: 5, bounds: lone }
  assert.deepEqual(tableToCell(north, { x: 455, y: 313 }), { x: 1, y: -1 })
})

test('every cell survives the round trip from every seat', () => {
  const shapes = [lone, { minX: -3, maxX: 0, minY: -1, maxY: 1 }, { minX: -1, maxX: 3, minY: 0, maxY: 3 }]
  for (const seat of seats) {
    for (const size of [5, 7] as const) {
      for (const bounds of shapes) {
        const frame = { seat, size, bounds }
        for (let y = -6; y <= 6; y++) {
          for (let x = -6; x <= 6; x++) assert.deepEqual(tableToCell(frame, cellToTable(frame, { x, y })), { x, y })
        }
      }
    }
  }
})

test('the island window holds 7 squares, or 9 in the 7×7 game', () => {
  assert.equal(7 * squareSize(5), 504)
  assert.equal(9 * squareSize(7), 504)
})

test('a rectangle contains its first pixel and not the one past its end', () => {
  const area = box(10, 20, 30, 40)
  assert.equal(contains(area, { x: 10, y: 20 }), true)
  assert.equal(contains(area, { x: 39, y: 59 }), true)
  assert.equal(contains(area, { x: 40, y: 30 }), false)
  assert.equal(contains(area, { x: 20, y: 60 }), false)
})

test('a drag held by its second square draws the first square one step back, from either side', () => {
  assert.deepEqual(firstSquareCenter({ seat: 2, size: 5, held: 0, turn: 0, x: 400, y: 700 }), { x: 400, y: 700 })
  assert.deepEqual(firstSquareCenter({ seat: 2, size: 5, held: 1, turn: 0, x: 400, y: 700 }), { x: 328, y: 700 })
  assert.deepEqual(firstSquareCenter({ seat: 0, size: 5, held: 1, turn: 0, x: 400, y: 200 }), { x: 472, y: 200 })
  assert.deepEqual(firstSquareCenter({ seat: 1, size: 7, held: 1, turn: 1, x: 400, y: 200 }), { x: 400, y: 256 })
})

test('the new-game question keeps its answers inside it, apart, and away from the button that opens it', () => {
  for (const side of ['north', 'south'] as const) {
    const [question, keep, end] = [controls.question[side], controls.keep[side], controls.end[side]]
    for (const { y, height } of [keep, end]) assert.ok(y >= question.y && y + height <= question.y + question.height)
    assert.equal(overlap(keep, end), false)
    assert.equal(overlap(question, controls.newGame.north) || overlap(question, controls.newGame.south), false)
  }
})
