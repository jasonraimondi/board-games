import { columnOf, rowOf, type Match, type Move, type Piece } from './match.ts'

const calm = matchMedia('(prefers-reduced-motion: reduce)')
const shards = [
  '50% 55%, 0 0, 45% 0', '50% 55%, 45% 0, 100% 0', '50% 55%, 100% 0, 100% 45%', '50% 55%, 100% 45%, 100% 100%',
  '50% 55%, 100% 100%, 55% 100%', '50% 55%, 55% 100%, 0 100%', '50% 55%, 0 100%, 0 60%', '50% 55%, 0 60%, 0 0',
]

export function drawPiece({ side, kind }: Pick<Piece, 'side' | 'kind'>) {
  const statue = document.createElement('span')
  statue.className = `statue ${side === 0 ? 'marble' : 'obsidian'}`
  statue.innerHTML = `<svg viewBox="0 0 100 120" aria-hidden="true"><use href="./pieces.svg#${kind}"/></svg>`
  return statue
}

export function createStatues(board: HTMLElement, layer: HTMLElement) {
  const statues = new Map<number, HTMLElement>()

  function place(statue: HTMLElement, square: number) {
    statue.style.left = `${columnOf(square) * 12.5}%`
    statue.style.top = `${rowOf(square) * 12.5}%`
    statue.style.zIndex = String(rowOf(square))
  }

  function show({ cells }: Match) {
    for (const statue of statues.values()) statue.remove()
    statues.clear()
    layer.append(...cells.flatMap((piece, square) => {
      if (!piece) return []
      const statue = drawPiece(piece)
      place(statue, square)
      statues.set(piece.id, statue)
      return statue
    }))
  }

  function shatter(piece: Piece, square: number) {
    statues.get(piece.id)!.remove()
    const dust = document.createElement('span')
    dust.className = 'dust'
    place(dust, square)
    layer.append(dust)
    dust.animate([{ transform: 'scale(.3)', opacity: .9 }, { transform: 'scale(2)', opacity: 0 }],
      { duration: 650, easing: 'ease-out' }).onfinish = () => dust.remove()

    for (const [index, shape] of shards.entries()) {
      const shard = drawPiece(piece)
      place(shard, square)
      shard.style.zIndex = '9'
      shard.style.clipPath = `polygon(${shape})`
      layer.append(shard)
      const angle = (index + .5) / shards.length * Math.PI * 2 - Math.PI * .75
      const reach = 60 + Math.random() * 60
      const x = Math.cos(angle) * reach
      const y = Math.sin(angle) * reach
      const spin = (Math.random() - .5) * 400
      shard.animate([
        { transform: 'none', opacity: 1, easing: 'ease-out' },
        { transform: `translate(${x}%, ${y - 25}%) rotate(${spin * .6}deg)`, opacity: 1, offset: .45, easing: 'ease-in' },
        { transform: `translate(${x * 1.3}%, ${y + 55}%) rotate(${spin}deg) scale(.6)`, opacity: 0 },
      ], { duration: 850 }).onfinish = () => shard.remove()
    }
    board.animate([
      { translate: '0 0' }, { translate: '-.5rem .3rem' }, { translate: '.4rem -.3rem' }, { translate: '-.2rem .1rem' }, { translate: '0 0' },
    ], { duration: 260 })
  }

  async function move(before: Match, { from, to, taken, rook }: Move) {
    if (calm.matches) return
    const piece = before.cells[from]!
    const statue = statues.get(piece.id)!
    const columns = columnOf(to) - columnOf(from)
    const rows = rowOf(to) - rowOf(from)
    const along = (part: number, scale = 1) =>
      `translate(${columns * part * 100}%, ${rows * part * 100}%) scale(${scale})`
    const travel = 280 + Math.hypot(columns, rows) * 70
    const leaps = piece.kind === 'knight' || taken !== undefined && piece.kind !== 'pawn' && taken !== to
    statue.style.zIndex = '8'
    statue.classList.add('awake')

    if (rook) {
      statues.get(before.cells[rook.from]!.id)!.animate(
        [{ transform: 'none' }, { transform: `translate(${(rook.to - rook.from) * 100}%)` }],
        { duration: travel, easing: 'ease-in-out', fill: 'forwards' },
      )
    }
    if (leaps) {
      await statue.animate([
        { transform: along(0), easing: 'ease-out' },
        { transform: along(.5, 1.45), easing: 'ease-in' },
        { transform: along(1) },
      ], { duration: travel + 120, fill: 'forwards' }).finished
    } else if (taken === to) {
      const reach = 1 - .75 / Math.max(Math.abs(columns), Math.abs(rows))
      await statue.animate([
        { transform: along(0), easing: 'ease-in-out' },
        { transform: along(reach), offset: .6, easing: 'ease-out' },
        { transform: along(reach - .1, 1.15), offset: .85, easing: 'ease-in' },
        { transform: along(1) },
      ], { duration: travel + 420, fill: 'forwards' }).finished
    } else {
      await statue.animate([{ transform: along(0) }, { transform: along(1) }],
        { duration: travel, easing: 'ease-in-out', fill: 'forwards' }).finished
    }
    if (taken !== undefined) {
      shatter(before.cells[taken]!, taken)
      await new Promise(resolve => setTimeout(resolve, 450))
    }
  }

  return { show, move }
}
