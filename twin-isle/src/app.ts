import type { Contact } from './contacts.ts'
import { dealGame, gameChoices, type GameChoice } from './deal.ts'
import { contains, menuButtons, newGamePanels, type Rect, type Side } from './layout.ts'
import { act } from './match.ts'
import { cancelTouches, createPlan, pauseDraft, touch, type Move, type Plan } from './plan.ts'
import { tableOf } from './table.ts'
import type { Match } from './types.ts'

type MenuAction = { readonly kind: 'show'; readonly side?: Side } | { readonly kind: 'deal'; readonly choice: GameChoice }
type MenuButton = { readonly area: Rect; readonly action: MenuAction }

export type App = {
  readonly match: Match
  readonly plan: Plan
  /** The side of the table that the open new-game panel faces. */
  readonly menu?: Side
  readonly menuTouches: ReadonlyMap<number, MenuButton>
}

export const createApp = (match: Match, plan: Plan = createPlan()): App => ({ match, plan, menuTouches: new Map() })

export const cancelAll = (app: App): App => ({ ...app, plan: cancelTouches(app.plan), menuTouches: new Map() })

export function receive(app: App, contact: Contact, { now, random }: { now: number; random: () => number }): App {
  const pressed = app.menuTouches.get(contact.id)
  if (pressed) {
    if (contact.phase === 'move') return app
    const menuTouches = new Map(app.menuTouches)
    menuTouches.delete(contact.id)
    const isTap = contact.phase === 'up' && contains(pressed.area, contact)
    return isTap ? runMenu(app, pressed.action, now, random) : { ...app, menuTouches }
  }
  if (contact.phase === 'down') {
    const button = menuButtonsOf(app.menu).find(({ area }) => contains(area, contact))
    if (button) return { ...app, menuTouches: new Map(app.menuTouches).set(contact.id, button) }
    if (app.menu && contains(newGamePanels[app.menu].panel, contact)) return app
  }
  const { plan, commit } = touch(app.plan, contact, tableOf(app.match, app.plan, now))
  return { ...app, plan, match: commit ? commitMove(app.match, commit.move) : app.match }
}

function menuButtonsOf(open: Side | undefined): readonly MenuButton[] {
  const toggles = (['north', 'south'] as const).map((side): MenuButton =>
    ({ area: menuButtons[side], action: { kind: 'show', side: open === side ? undefined : side } }))
  if (!open) return toggles
  const { choices, close } = newGamePanels[open]
  return [
    ...toggles,
    ...gameChoices.flatMap((choice, index): readonly MenuButton[] => {
      const area = choices[index]
      return area ? [{ area, action: { kind: 'deal', choice } }] : []
    }),
    { area: close, action: { kind: 'show' } },
  ]
}

function runMenu(app: App, action: MenuAction, now: number, random: () => number): App {
  switch (action.kind) {
    case 'show': return { ...app, plan: pauseDraft(app.plan, now), menu: action.side, menuTouches: new Map() }
    case 'deal': return createApp(dealGame(action.choice, random), pauseDraft(createPlan(), now))
  }
}

function commitMove(match: Match, { placement, claim }: Move): Match {
  if (match.phase.kind !== 'opening') return act(match, { kind: 'turn', placement, claim })
  if (claim === undefined) throw new Error('An opening move must claim a tile')
  return act(match, { kind: 'claim', slot: claim })
}
