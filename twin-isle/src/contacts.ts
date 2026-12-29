import { BoardContactPhase, BoardContactType, type BoardContact } from '@board.fun/web-sdk'
import type { Piece } from './pieces.ts'

export type Contact = {
  readonly id: number
  readonly phase: 'down' | 'move' | 'up' | 'cancel'
  /** Pixels on the 1920x1080 table. */
  readonly x: number
  readonly y: number
}

const boardPhases: { readonly [phase in BoardContactPhase]?: Contact['phase'] } = {
  [BoardContactPhase.Began]: 'down',
  [BoardContactPhase.Moved]: 'move',
  [BoardContactPhase.Ended]: 'up',
  [BoardContactPhase.Canceled]: 'cancel',
}

const pointerPhases = new Map<string, Contact['phase']>([
  ['pointerdown', 'down'],
  ['pointermove', 'move'],
  ['pointerup', 'up'],
  ['pointercancel', 'cancel'],
])

export const fromBoard = (contacts: readonly BoardContact[]): readonly Contact[] =>
  contacts.flatMap(({ contactId, type, phase, x, y }) => {
    const known = boardPhases[phase]
    return known && type === BoardContactType.Finger ? [{ id: contactId, phase: known, x, y }] : []
  })

/** The Pieces that stand on Board in this frame. Unlike a finger, one that does not move is still in every frame. */
export const piecesOn = (contacts: readonly BoardContact[]): readonly Piece[] =>
  contacts.flatMap(({ type, phase, glyphId, x, y }) =>
    type !== BoardContactType.Glyph || phase === BoardContactPhase.Ended || phase === BoardContactPhase.Canceled
      ? [] : [{ glyph: glyphId, x, y }])

export function fromPointer(
  event: Pick<PointerEvent, 'type' | 'pointerId' | 'clientX' | 'clientY'>,
  table: Pick<DOMRect, 'left' | 'top' | 'width' | 'height'>,
): Contact | undefined {
  const phase = pointerPhases.get(event.type)
  return phase && {
    id: event.pointerId,
    phase,
    x: (event.clientX - table.left) * 1920 / table.width,
    y: (event.clientY - table.top) * 1080 / table.height,
  }
}
