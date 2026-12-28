import type { Contact } from './contacts.ts'
import { dealGame } from './deal.ts'
import { contains, controls, seatAreas, seats, sides, type Rect, type Side } from './layout.ts'
import { act, turnOf } from './match.ts'
import { cancelTouches, createPlan, pauseDraft, touch, type Move, type Plan } from './plan.ts'
import { canStart, chooseSize, newSetup, toggleBonus, toggleSeat, type Bonuses, type Setup } from './setup.ts'
import { tableOf } from './table.ts'
import type { Match, Seat } from './types.ts'

type Command =
  | { readonly kind: 'seat'; readonly seat: Seat }
  | { readonly kind: 'size'; readonly size: Setup['size'] }
  | { readonly kind: 'bonus'; readonly bonus: keyof Bonuses }
  | { readonly kind: 'deal' | 'setup' | 'keep' | 'sound' }
  | { readonly kind: 'ask'; readonly side: Side }
type Button = { readonly area: Rect; readonly command: Command }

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
  readonly buttonTouches: ReadonlyMap<number, Button>
  readonly buttonsOpenAt: number
}

const buttonPauseMs = 300

export function createApp(match?: Match, plan: Plan = createPlan()): App {
  const setup = match
    ? { ...newSetup, seats: match.players.map(({ seat }) => seat), size: match.players[0]?.island.size ?? 5 }
    : newSetup
  return { setup, match, plan, isAgain: false, isMuted: false, buttonTouches: new Map(), buttonsOpenAt: 0 }
}

export const cancelAll = (app: App): App => ({ ...app, plan: cancelTouches(app.plan), buttonTouches: new Map() })

export function receive(app: App, contact: Contact, { now, random }: { now: number; random: () => number }): App {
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
  const { plan, commit } = touch(app.plan, contact, tableOf(app.match, app.plan, now))
  if (!commit) return { ...app, plan }
  const match = commitMove(app.match, commit.move)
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
