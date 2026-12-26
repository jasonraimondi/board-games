import { Board, BoardContactPhase } from '@board.fun/web-sdk'

export function connectBoard(onPause: (paused: boolean) => void) {
  if (!Board.isOnDevice) return

  // The SDK handles the tap first. A second WebView click can hit the card beneath a dismissed menu.
  document.addEventListener('click', event => {
    if (event.detail > 0) event.stopImmediatePropagation()
  }, true)

  const pieces = new Map<number, HTMLButtonElement>()
  let paused = false
  Board.pause.setContext({ gameName: 'Reef Pairs', offerSaveOption: false })
  Board.pause.onResult(({ action }) => {
    if (action === 'quit') Board.application.quit()
  })
  Board.application.onPause(() => {
    paused = true
    for (const card of pieces.values()) card.classList.remove('target')
    pieces.clear()
    onPause(true)
  })
  Board.application.onResume(() => {
    paused = false
    onPause(false)
  })

  Board.input.subscribe(contacts => {
    if (paused) return
    for (const { contactId, phase, x, y, glyphId } of contacts) {
      const button = document.elementFromPoint(
        x * innerWidth / 1920, y * innerHeight / 1080,
      )?.closest('button')
      if (!glyphId) {
        if (phase !== BoardContactPhase.Began || !button) continue
        const menu = button.closest('dialog')
        button.click()
        if (menu && !menu.open) return
        continue
      }

      const previous = pieces.get(contactId)
      previous?.classList.remove('target')
      pieces.delete(contactId)
      if (phase === BoardContactPhase.Canceled) continue
      if (phase === BoardContactPhase.Ended) {
        if (previous?.isConnected) previous.click()
      } else if (button?.matches('.card:not([aria-disabled="true"])')) {
        pieces.set(contactId, button)
        button.classList.add('target')
      }
    }
  })
}
