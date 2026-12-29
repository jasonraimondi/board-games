import test from 'node:test'
import assert from 'node:assert/strict'
import { allowsLargeIslands, canStart, chooseSize, newSetup, toggleBonus, toggleSeat } from '../src/setup.ts'
import type { Seat } from '../src/types.ts'

const seated = (...seats: Seat[]) => seats.reduce(toggleSeat, newSetup)

test('a new setup has no seats, 5×5 islands and no bonuses', () => {
  assert.deepEqual(newSetup, { seats: [], size: 5, bonuses: { centered: false, complete: false }, pickWith: 'fingers' })
})

test('seats stay in table order whatever order people sit in', () => {
  assert.deepEqual(seated(3, 0, 2).seats, [0, 2, 3])
  assert.deepEqual(seated(3, 0, 2, 0).seats, [2, 3])
})

test('two to four players can start', () => {
  assert.deepEqual([seated(), seated(1), seated(1, 2), seated(0, 1, 2), seated(0, 1, 2, 3)].map(canStart), [false, false, true, true, true])
})

test('7×7 is only for two players', () => {
  assert.deepEqual([seated(), seated(1), seated(1, 2), seated(0, 1, 2), seated(0, 1, 2, 3)].map(allowsLargeIslands), [false, false, true, false, false])
  assert.equal(chooseSize(seated(0, 1), 7).size, 7)
  assert.equal(chooseSize(seated(0, 1, 2), 7).size, 5)
})

test('a third player or an empty seat brings the size back to 5×5', () => {
  const large = chooseSize(seated(0, 3), 7)
  assert.equal(toggleSeat(large, 1).size, 5)
  assert.equal(toggleSeat(large, 0).size, 5)
})

test('each bonus switches on its own and keeps the seats', () => {
  const setup = toggleBonus(seated(0, 1), 'complete')
  assert.deepEqual(setup, { seats: [0, 1], size: 5, bonuses: { centered: false, complete: true }, pickWith: 'fingers' })
  assert.deepEqual(toggleBonus(toggleBonus(setup, 'centered'), 'complete').bonuses, { centered: true, complete: false })
})
