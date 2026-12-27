import test from 'node:test'
import assert from 'node:assert/strict'
import { connectBoard } from '../src/board.ts'

test('sliding a Piece picks the square it is lifted from, and a canceled Piece picks nothing', () => {
  const picked: string[] = []
  const square = (name: string) => ({
    isConnected: true,
    classList: { add() {}, remove() {} },
    matches: (selector: string) => selector === '.square',
    click: () => picked.push(name),
  })
  const left = square('left')
  const right = square('right')
  const boardTouch = { postMessage() {}, onmessage(_event: MessageEvent) {} }
  Object.assign(globalThis, {
    window: { BoardSDK: { setPauseContext() {} }, boardTouch },
    document: Object.assign(new EventTarget(), {
      elementFromPoint: (x: number) => ({ closest: () => x < 960 ? left : right }),
    }),
    innerWidth: 1920,
    innerHeight: 1080,
  })
  connectBoard(() => {})

  const began = 1, moved = 2, ended = 3, canceled = 4
  function contact(id: number, p: number, x: number) {
    boardTouch.onmessage(new MessageEvent('message', { data: JSON.stringify({ c: [{ id, p, g: 7, x, y: 540 }] }) }))
  }
  contact(1, began, 100)
  contact(1, moved, 1500)
  assert.deepEqual(picked, [])
  contact(1, ended, 1500)
  assert.deepEqual(picked, ['right'])
  contact(2, began, 100)
  contact(2, canceled, 100)
  assert.deepEqual(picked, ['right'])
})
