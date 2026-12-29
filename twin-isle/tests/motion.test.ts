import test from 'node:test'
import assert from 'node:assert/strict'

Object.assign(globalThis, { matchMedia: () => ({ matches: false }) })
const { holdStill, slide } = await import('../src/motion.ts')

function chart() {
  const calls: string[] = []
  const element = {
    animate: () => {
      calls.push('slide')
      return { finish: () => calls.push('finish') }
    },
    getAnimations: () => {
      calls.push('recalculate styles')
      return []
    },
  }
  return { calls, element: element as unknown as Element }
}

test('holding a tile ends the slide of its island', () => {
  const { calls, element } = chart()
  slide(element, 'translate(0px)', 'translate(72px)')
  holdStill(element)
  assert.deepEqual(calls, ['slide', 'finish'])
})

test('a drag over a still island asks the browser for nothing', () => {
  const { calls, element } = chart()
  holdStill(element)
  holdStill(element)
  assert.deepEqual(calls, [])
})
