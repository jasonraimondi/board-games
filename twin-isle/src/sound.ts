import type { Change } from './changes.ts'

type Tune = 'claim' | 'place' | 'discard' | 'turn' | 'early' | 'took' | 'aim' | 'end'
export type Cue = { readonly tune: Tune; readonly after: number }
type Note = { readonly at: number; readonly from: number; readonly to: number; readonly length: number; readonly level: number; readonly wave: OscillatorType }

const bell = (at: number, pitch: number, length: number, level = 0.05): Note =>
  ({ at, from: pitch, to: pitch, length, level, wave: 'sine' })

const tunes: Readonly<Record<Tune, readonly Note[]>> = {
  claim: [bell(0, 660, 0.14)],
  place: [{ at: 0, from: 210, to: 95, length: 0.16, level: 0.14, wave: 'triangle' }],
  discard: [
    { at: 0, from: 330, to: 220, length: 0.16, level: 0.06, wave: 'triangle' },
    { at: 0.15, from: 220, to: 130, length: 0.26, level: 0.06, wave: 'triangle' },
  ],
  turn: [bell(0, 440, 0.2, 0.08), bell(0.12, 587, 0.2, 0.08), bell(0.24, 880, 0.45, 0.08)],
  early: [bell(0, 196, 0.12, 0.09), bell(0.14, 165, 0.2, 0.09)],
  took: [bell(0, 523, 0.14, 0.07), bell(0.1, 784, 0.3, 0.07)],
  aim: [bell(0, 1175, 0.06, 0.03)],
  end: [bell(0, 392, 0.5), bell(0.16, 494, 0.5), bell(0.32, 587, 0.5), bell(0.48, 784, 1.1)],
}

/** Seconds from the action. Done places a tile and passes the turn at once, so the second tune waits for the first. */
export function cuesFor(changes: readonly Change[]): readonly Cue[] {
  const hasMove = changes.some(({ kind }) => kind === 'placed' || kind === 'discarded')
  return changes.flatMap((change): readonly Cue[] => {
    switch (change.kind) {
      case 'claimed': return [{ tune: 'claim', after: 0 }]
      case 'placed': return [{ tune: 'place', after: 0 }]
      case 'discarded': return [{ tune: 'discard', after: 0 }]
      case 'dealt': return []
      case 'turn': return [{ tune: 'turn', after: hasMove ? 0.35 : 0 }]
      case 'early': return [{ tune: 'early', after: 0 }]
      case 'took': return [{ tune: 'took', after: 0 }]
      case 'aimed': return [{ tune: 'aim', after: 0 }]
      case 'over': return [{ tune: 'end', after: 0.45 }]
    }
  })
}

export function createSound() {
  const context = new AudioContext()
  const volume = context.createGain()
  volume.connect(context.destination)

  function play({ at, from, to, length, level, wave }: Note, start: number) {
    const begin = start + at
    const end = begin + length
    const pitch = context.createOscillator()
    const envelope = context.createGain()
    pitch.type = wave
    pitch.frequency.setValueAtTime(from, begin)
    pitch.frequency.exponentialRampToValueAtTime(to, end)
    envelope.gain.setValueAtTime(0, begin)
    envelope.gain.linearRampToValueAtTime(level, begin + 0.008)
    envelope.gain.exponentialRampToValueAtTime(0.0001, end)
    pitch.connect(envelope).connect(volume)
    pitch.start(begin)
    pitch.stop(end)
  }

  return {
    /** Browsers keep audio suspended until a touch. The resume promise stays pending until then, so nothing waits for it. */
    wake() { if (context.state !== 'running') void context.resume() },
    rest() { void context.suspend() },
    mute(isMuted: boolean) { volume.gain.value = isMuted ? 0 : 1 },
    play(changes: readonly Change[]) {
      if (context.state !== 'running') return
      for (const { tune, after } of cuesFor(changes)) {
        for (const note of tunes[tune]) play(note, context.currentTime + after)
      }
    },
  }
}
