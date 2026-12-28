import test from 'node:test'
import assert from 'node:assert/strict'
import { BoardContactPhase, BoardContactType, type BoardContact } from '@board.fun/web-sdk'
import { fromBoard, fromPointer } from '../src/contacts.ts'

const finger = (contactId: number, phase: BoardContactPhase, x: number, y: number): BoardContact =>
  ({ contactId, phase, x, y, orientation: 0, type: BoardContactType.Finger, glyphId: 0, isTouched: false })

const fullSize = { left: 0, top: 0, width: 1920, height: 1080 }

test('Board fingers become events in the order the SDK delivers them', () => {
  assert.deepEqual(fromBoard([
    finger(7, BoardContactPhase.Began, 100, 200),
    finger(3, BoardContactPhase.Moved, 1800, 900),
    finger(9, BoardContactPhase.Ended, 5, 6),
    finger(4, BoardContactPhase.Canceled, 7, 8),
  ]), [
    { id: 7, phase: 'down', x: 100, y: 200 },
    { id: 3, phase: 'move', x: 1800, y: 900 },
    { id: 9, phase: 'up', x: 5, y: 6 },
    { id: 4, phase: 'cancel', x: 7, y: 8 },
  ])
})

test('a finger that stays still sends nothing', () => {
  assert.deepEqual(fromBoard([finger(7, BoardContactPhase.Stationary, 100, 200)]), [])
})

test('a Piece sends nothing, even next to a finger', () => {
  const piece = { ...finger(1, BoardContactPhase.Began, 50, 60), type: BoardContactType.Glyph, glyphId: 4 }
  assert.deepEqual(fromBoard([piece, finger(2, BoardContactPhase.Began, 70, 80)]), [
    { id: 2, phase: 'down', x: 70, y: 80 },
  ])
})

test('each browser pointer event has the matching phase', () => {
  const phases = ['pointerdown', 'pointermove', 'pointerup', 'pointercancel']
    .map(type => fromPointer({ type, pointerId: 1, clientX: 0, clientY: 0 }, fullSize)?.phase)
  assert.deepEqual(phases, ['down', 'move', 'up', 'cancel'])
  assert.equal(fromPointer({ type: 'pointerover', pointerId: 1, clientX: 0, clientY: 0 }, fullSize), undefined)
})

test('browser pointers scale up from a table shown smaller and off the corner', () => {
  assert.deepEqual(
    fromPointer({ type: 'pointerdown', pointerId: 12, clientX: 490, clientY: 155 }, { left: 10, top: 20, width: 960, height: 540 }),
    { id: 12, phase: 'down', x: 960, y: 270 },
  )
})
