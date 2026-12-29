import { advance, receive, see, type App, type Clock } from './app.ts'
import { changesBetween, type Change } from './changes.ts'
import type { Contact } from './contacts.ts'
import type { Piece } from './pieces.ts'

type Touches = {
  readonly contacts: readonly Contact[]
  /** Every Piece that Board sees now. Absent when Board did not report, as when only time has passed. */
  readonly found?: readonly Piece[]
}

/** One frame from Board, one pointer event in a browser, or one ring of the alarm. Pieces come first, so that the hand on a Piece is known as one. */
export function playFrame(before: App, { contacts, found }: Touches, clock: Clock): { readonly app: App; readonly changes: readonly Change[] } {
  const changes: Change[] = []
  let app = found ? see(before, found, clock.now) : before
  const go = (next: App) => {
    changes.push(...changesBetween(app, next))
    app = next
  }
  for (const contact of contacts) go(receive(app, contact, clock))
  go(advance(app, clock.now))
  return { app, changes }
}
