import test from 'node:test'
import assert from 'node:assert/strict'
import { readdirSync, readFileSync } from 'node:fs'
import { artFiles, homeOf, pictureOf } from '../src/art.ts'
import { createIsland, place } from '../src/island.ts'
import { groundMarkup, starsMarkup, type Land } from '../src/land.ts'
import { tiles } from '../src/tiles.ts'
import type { PaintedSquare, Placement, Turn } from '../src/types.ts'

const square = (terrain: PaintedSquare['terrain'], picture: PaintedSquare['picture'] = 0, stars: PaintedSquare['stars'] = 0): PaintedSquare =>
  ({ terrain, stars, picture })
const picturesIn = (markup: string) => [...markup.matchAll(/art\/([a-z]+-\d)\.webp/g)].map(([, name]) => name)
const seamsIn = (markup: string) => [...markup.matchAll(/art\/([a-z]+-(?:across|level))\.webp" x="(\S+)" y="(\S+)"/g)].map(([, ...seam]) => seam)
const coastOf = (markup: string) => markup.match(/class="coast" d="([^"]*)"/)?.[1]

test('the pictures that load are exactly those in public/art', () => {
  const found = readdirSync(new URL('../public/art', import.meta.url)).map(name => `./art/${name}`)
  assert.equal(artFiles.length, 56)
  assert.deepEqual([...artFiles].sort(), found.sort())
})

test('every tile has pictures that load', () => {
  for (const { squares } of tiles) for (const each of squares) assert.ok(artFiles.includes(pictureOf(each)))
  assert.ok(artFiles.includes(homeOf('neutral')))
})

test('a tile keeps its pictures when it is turned and placed', () => {
  const tile = tiles[47]!
  const placements: readonly (readonly [Turn, Placement['at']])[] = [[0, { x: 1, y: 0 }], [1, { x: 0, y: 1 }], [2, { x: -1, y: 0 }], [3, { x: 0, y: -1 }]]
  for (const [turn, at] of placements) {
    const { squares } = place(createIsland(5), tile, { at, turn })
    assert.deepEqual(picturesIn(groundMarkup(squares, 72)), ['dunes-4', 'volcano-1'])
  }
})

test('squares of one terrain join, and a line runs only round the region', () => {
  const land: Land = new Map([['1,0', square('palms', 0)], ['2,0', square('palms', 1)], ['1,1', square('palms', 2)]])
  const markup = groundMarkup(land, 88)
  assert.deepEqual(seamsIn(markup), [['palms-across', '164', '0'], ['palms-level', '88', '76']])
  assert.equal(coastOf(markup), 'M88 0v88M88 0h88M264 0v88M176 88h88M176 0h88M176 88v88M88 176h88M88 88v88')
})

test('different terrains have a line between them and no seam', () => {
  const markup = groundMarkup(new Map([['0,0', square('dunes')], ['1,0', square('lagoon')]]), 88)
  assert.deepEqual(seamsIn(markup), [])
  assert.ok(coastOf(markup)?.startsWith('M88 0v88'))
})

test('stars stand on one badge at the left, and at the outer edge in the row', () => {
  const land: Land = new Map([['0,0', square('dunes', 0, 1)], ['1,0', square('volcano', 0, 3)]])
  const badges = (markup: string) => [...markup.matchAll(/href="#stars-(\d)" transform="translate\((\S+) 0\) scale\(0.88\) translate\((\d+) 0\)/g)].map(([, ...badge]) => badge)
  assert.deepEqual(badges(starsMarkup(land, 88)), [['1', '0', '0'], ['3', '88', '0']])
  assert.deepEqual(badges(starsMarkup(land, 88, { isDraft: true })), [['1', '0', '0'], ['3', '88', '67']])
  const page = readFileSync(new URL('../index.html', import.meta.url), 'utf8')
  for (const count of [1, 2, 3]) {
    const badge = page.match(new RegExp(`<g id="stars-${count}">.*</g>`))?.[0] ?? ''
    assert.equal(badge.match(/#star"/g)?.length, count)
  }
})
