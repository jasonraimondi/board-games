import type { Contact } from './contacts.ts'
import { dealGame } from './deal.ts'
import { contains, controls, seatAreas, seats, sides, type Rect, type Side } from './layout.ts'
import { act, turnOf } from './match.ts'
import { cancelTouches, commit, createPlan, pauseDraft, settlingMove, touch, type Commit, type Move, type Plan } from './plan.ts'
import { canStart, chooseSize, newSetup, toggleBonus, toggleSeat, type Bonuses, type Setup } from './setup.ts'
import { tableOf, turnState } from './table.ts'
import type { Match, Seat } from './types.ts'

type Command =
  | { readonly kind: 'seat'; readonly seat: Seat }
  | { readonly kind: 'size'; readonly size: Setup['size'] }
  | { readonly kind: 'bonus'; readonly bonus: keyof Bonuses }
  | { readonly kind: 'deal' | 'setup' | 'keep' | 'sound' }
  | { readonly kind: 'ask'; readonly side: Side }
type Button = { readonly area: Rect; readonly command: Command }

/** A finished move that takes effect at `endsAt`, unless its player changes it. */
export type Settling = { readonly key: string; readonly endsAt: number; readonly length: number }

export type App = {
  readonly setup: Setup
  /** Absent on the start screen. */
  readonly match?: Match
  readonly plan: Plan
  /** The active seat also took the turn before this one. */
  readonly isAgain: boolean
  /** The side of the table that the open "Start a new game?" question faces. */
  readonly asking?: Side
  readonly isMuted: boolean
  readonly settling?: Settling
  readonly buttonTouches: ReadonlyMap<number, Button>
  readonly buttonsOpenAt: number
}

const buttonPauseMs = 300
const pickMs = 2000
const discardMs = 4000

export function createApp(match?: Match, plan: Plan = createPlan()): App {
  const setup = match
    ? { ...newSetup, seats: match.players.map(({ seat }) => seat), size: match.players[0]?.island.size ?? 5 }
    : newSetup
  return { setup, match, plan, isAgain: false, isMuted: false, buttonTouches: new Map(), buttonsOpenAt: 0 }
}

/** Also gives a finished move its whole time again. */
export const cancelAll = (app: App, now: number): App =>
  settled({ ...app, plan: cancelTouches(app.plan), buttonTouches: new Map(), settling: undefined }, now)

function settled(app: App, now: number): App {
  const { match, plan, asking, settling } = app
  const move = match && !asking && settlingMove(plan, turnState(match))
  if (!move) return settling ? { ...app, settling: undefined } : app
  const key = JSON.stringify([match.phase, match.deck.length, move])
  if (key === settling?.key) return app
  const length = move.claim === undefined ? discardMs : pickMs
  return { ...app, settling: { key, endsAt: now + length, length } }
}

/** Ends the turn when the time to change a finished move is over. */
export function advance(app: App, now: number): App {
  const { match, plan, settling } = app
  if (!match || !settling || now < settling.endsAt) return app
  return settled(finish(app, match, commit(plan, { ...turnState(match), now }), now), now)
}

export const receive = (app: App, contact: Contact, clock: Clock): App => settled(respond(app, contact, clock), clock.now)

type Clock = { readonly now: number; readonly random: () => number }

function respond(app: App, contact: Contact, { now, random }: Clock): App {
  const pressed = app.buttonTouches.get(contact.id)
  if (pressed) {
    if (contact.phase === 'move') return app
    const buttonTouches = new Map(app.buttonTouches)
    buttonTouches.delete(contact.id)
    const lifted = { ...app, buttonTouches }
    return contact.phase === 'up' && contains(pressed.area, contact) ? run(lifted, pressed.command, now, random) : lifted
  }
  if (contact.phase === 'down') {
    const button = buttonsOf(app).find(({ area }) => contains(area, contact))
    if (button) {
      return now < app.buttonsOpenAt ? app
        : { ...app, buttonTouches: new Map(app.buttonTouches).set(contact.id, button) }
    }
    if (app.asking && contains(controls.question[app.asking], contact)) return app
  }
  if (!app.match) return app
  return finish(app, app.match, touch(app.plan, contact, tableOf(app.match, app.plan, now)), now)
}

function finish(app: App, before: Match, { plan, commit }: { readonly plan: Plan; readonly commit?: Commit }, now: number): App {
  if (!commit) return { ...app, plan }
  const match = commitMove(before, commit.move)
  return match.phase.kind === 'over' ? changeScreen(app, now, { match, plan }) : { ...app, plan, match, isAgain: turnOf(match)?.seat === commit.seat }
}

const changeScreen = (app: App, now: number, { match, plan }: Pick<App, 'match' | 'plan'>): App => ({
  ...app, match, plan: pauseDraft(plan, now), isAgain: false, asking: undefined, buttonTouches: new Map(), buttonsOpenAt: now + buttonPauseMs,
})

function buttonsOf({ match, asking }: App): readonly Button[] {
  const onBothSides = (area: Readonly<Record<Side, Rect>>, command: Command) =>
    sides.map((side): Button => ({ area: area[side], command }))
  const sound = onBothSides(controls.sound, { kind: 'sound' })
  if (!match) {
    return [
      ...sound,
      ...seats.map((seat): Button => ({ area: seatAreas[seat].island, command: { kind: 'seat', seat } })),
      ...onBothSides(controls.five, { kind: 'size', size: 5 }),
      ...onBothSides(controls.seven, { kind: 'size', size: 7 }),
      ...onBothSides(controls.centered, { kind: 'bonus', bonus: 'centered' }),
      ...onBothSides(controls.complete, { kind: 'bonus', bonus: 'complete' }),
      ...onBothSides(controls.start, { kind: 'deal' }),
    ]
  }
  if (match.phase.kind === 'over') {
    return [...sound, ...onBothSides(controls.again, { kind: 'deal' }), ...onBothSides(controls.change, { kind: 'setup' })]
  }
  return [
    ...sound,
    ...sides.map((side): Button => ({ area: controls.newGame[side], command: { kind: 'ask', side } })),
    ...(asking ? [
      { area: controls.keep[asking], command: { kind: 'keep' } },
      { area: controls.end[asking], command: { kind: 'setup' } },
    ] as const : []),
  ]
}

function run(app: App, command: Command, now: number, random: () => number): App {
  switch (command.kind) {
    case 'seat': return { ...app, setup: toggleSeat(app.setup, command.seat) }
    case 'size': return { ...app, setup: chooseSize(app.setup, command.size) }
    case 'bonus': return { ...app, setup: toggleBonus(app.setup, command.bonus) }
    case 'sound': return { ...app, isMuted: !app.isMuted }
    case 'ask': return { ...app, plan: pauseDraft(app.plan, now), asking: command.side }
    case 'keep': return { ...app, plan: pauseDraft(app.plan, now), asking: undefined }
    case 'setup': return changeScreen(app, now, { plan: createPlan() })
    case 'deal': return canStart(app.setup)
      ? changeScreen(app, now, { match: dealGame(app.setup, random), plan: createPlan() }) : app
  }
}

function commitMove(match: Match, { placement, claim }: Move): Match {
  if (match.phase.kind !== 'opening') return act(match, { kind: 'turn', placement, claim })
  if (claim === undefined) throw new Error('An opening move must claim a tile')
  return act(match, { kind: 'claim', slot: claim })
}
