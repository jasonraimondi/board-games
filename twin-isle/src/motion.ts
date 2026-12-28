import type { Point } from './layout.ts'

const calm = matchMedia('(prefers-reduced-motion: reduce)')

function play(element: Element, frames: Keyframe[], timing: KeyframeAnimationOptions) {
  if (!calm.matches) element.animate(frames, { easing: 'ease-out', ...timing })
}

export const settle = (square: SVGElement, middle: Point) => {
  square.style.transformOrigin = `${middle.x}px ${middle.y}px`
  play(square, [{ scale: 1.16, offset: 0 }, { scale: 0.97, offset: 0.7 }, { scale: 1, offset: 1 }], { duration: 260 })
}

export const slide = (chart: Element, from: string, to: string) =>
  play(chart, [{ transform: from }, { transform: to }], { duration: 250 })

/** Ends a slide at once, so a tile is never aimed at an island that is still moving. */
export function holdStill(chart: Element) {
  for (const animation of chart.getAnimations()) animation.finish()
}

export const moveOver = (slot: Element, distance: number) =>
  play(slot, [{ translate: `${distance}px` }, { translate: '0px' }], { duration: 300, easing: 'ease-in-out' })

export const appear = (element: Element, delay = 0) =>
  play(element, [{ opacity: 0 }, { opacity: 1 }], { duration: 200, delay, fill: 'backwards' })

/** The next player's pawn grows in the middle of the table and flies to that player's corner. */
export const fly = (pawn: Element, { x, y }: Point) =>
  play(pawn, [
    { opacity: 0, translate: '0px 0px', scale: 1 },
    { opacity: 1, translate: '0px 0px', scale: 3, offset: 0.25, easing: 'ease-in-out' },
    { opacity: 1, translate: `${x}px ${y}px`, scale: 1 },
  ], { duration: 750 })

export const land = (badge: Element) =>
  play(badge, [{ scale: 0.4 }, { scale: 1.3, offset: 0.5 }, { scale: 1 }], { duration: 380, delay: 700, fill: 'backwards' })

export const rise = (label: Element, distance: number) =>
  play(label, [
    { opacity: 0, translate: '0px 0px' },
    { opacity: 1, translate: `0px ${distance * 0.4}px`, offset: 0.2 },
    { opacity: 1, translate: `0px ${distance * 0.8}px`, offset: 0.75 },
    { opacity: 0, translate: `0px ${distance}px` },
  ], { duration: 1000 })
