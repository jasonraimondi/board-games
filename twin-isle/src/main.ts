import './style.css'
import { fixtures } from './fixtures.ts'
import { createView } from './view.ts'

const name = new URLSearchParams(location.search).get('fixture') ?? 'four'
const scene = fixtures[name]
if (!scene) throw new Error(`No fixture ${name}. Try ${Object.keys(fixtures).join(', ')}`)
createView(document.querySelector('main')!)(scene)
