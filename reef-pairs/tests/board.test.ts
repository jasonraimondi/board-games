import test from 'node:test'
import assert from 'node:assert/strict'
import { connectBoard } from '../src/board.ts'

test('a Board tap dismisses the menu without also activating the card below', () => {
  const menu = { open: true }
  let flips = 0
  const boardTouch = { postMessage() {}, onmessage(_event: MessageEvent) {} }
  const page = new EventTarget()
  const button = {
    closest: () => menu.open ? menu : null,
    click: () => page.dispatchEvent(new CustomEvent('click', { detail: 0 })),
  }
  Object.assign(globalThis, {
    window: { BoardSDK: { setPauseContext() {} }, boardTouch },
    document: Object.assign(page, { elementFromPoint: () => ({ closest: () => button }) }),
    innerWidth: 1920,
    innerHeight: 1080,
  })
  connectBoard(() => {})
  page.addEventListener('click', () => {
    if (menu.open) menu.open = false
    else flips++
  })

  function tap(id: number) {
    for (const p of [1, 3]) {
      const data = JSON.stringify({ c: [{ id, p, g: 0, x: 960, y: 540 }] })
      boardTouch.onmessage(new MessageEvent('message', { data }))
    }
    page.dispatchEvent(new CustomEvent('click', { detail: 1 }))
  }

  tap(1)
  assert.equal(menu.open, false)
  assert.equal(flips, 0)
  tap(2)
  assert.equal(flips, 1)
})
