import test from 'node:test'
import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'

registerHooks({
  load: (url, context, next) => url.endsWith('.css') ? { format: 'module', source: '', shortCircuit: true } : next(url, context),
})

/** Stands for the whole page: every property, call and element is this same object, and every list is empty. */
const page: object = new Proxy(function () {}, {
  get: (_, key) => key === Symbol.toPrimitive ? () => 0 : key === Symbol.iterator ? () => [].values() : page,
  set: () => true,
  apply: () => page,
  construct: () => page,
})

test("the game starts with a menu for Board's settings button", async () => {
  const contexts: unknown[] = []
  Object.assign(globalThis, {
    window: {
      BoardSDK: { setPauseContext: (context: string) => contexts.push(JSON.parse(context)) },
      boardTouch: { postMessage() {} },
      addEventListener() {},
    },
    document: page,
    location: { search: '' },
    innerWidth: 1920,
    innerHeight: 1080,
    addEventListener() {},
    requestAnimationFrame() {},
    matchMedia: () => page,
    AudioContext: page,
    Image: page,
  })
  await import('../src/main.ts')
  assert.deepEqual(contexts, [{ gameName: 'Twin Isle', offerSaveOption: false }])
})
