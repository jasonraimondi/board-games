package family

private const val MINUTE = 60_000L

data class Blinds(val small: Long, val big: Long)

data class Place(val seat: Int, val place: Int, val tied: Boolean, val chips: Long, val out: Boolean)

fun blindLevels(rules: Rules): List<Blinds> {
    val everyChip = rules.start * 2 * 6
    val factors = sequence {
        yield(1L)
        var scale = 1L
        while (true) {
            for (step in listOf(2, 3, 5, 8, 12)) yield(step * scale)
            scale *= 10
        }
    }
    val rising = factors.takeWhile { rules.big * it < everyChip }.toList()
    return factors.take(rising.size + 1).map { Blinds(rules.small * it, rules.big * it) }.toList()
}

class Night(rules: Rules) {
    private class Exit(val moment: Int, val chips: Long)

    private val levels = blindLevels(rules)
    private val period = rules.minutes * MINUTE
    private var elapsed = 0L
    private var level = 0
    private val due get() = minOf(elapsed / period, levels.lastIndex.toLong()).toInt()
    var raised = false
        private set
    val blinds get() = levels[level]
    val next get() = levels.getOrNull(maxOf(due, level + 1))
    val minutesLeft get() = if (due > level || next == null) 0L else ((due + 1) * period - elapsed + MINUTE - 1) / MINUTE

    private var players = emptySet<Int>()
    private var handChips = emptyMap<Int, Long>()
    private val refilled = mutableSetOf<Int>()
    private val busts = mutableMapOf<Int, Exit>()
    private val exits = mutableMapOf<Int, Exit>()
    private var finals = emptyMap<Int, Long>()
    private var moment = 0

    val started get() = players.isNotEmpty()
    val over get() = finals.isNotEmpty()
    val asking get() = if (over) emptySet() else busts.keys - exits.keys
    private val left get() = players - exits.keys

    fun elapse(millis: Long) { elapsed += millis }

    fun deal(stacks: Map<Int, Long>) {
        if (!started) players = stacks.keys.toSet()
        handChips = stacks.toMap()
    }

    fun settle(stacks: Map<Int, Long>) {
        moment++
        for (seat in left.filter { stacks.getValue(it) == 0L }) {
            busts[seat] = Exit(moment, handChips.getValue(seat))
            if (seat in refilled) goOut(seat)
        }
        finishIfWon(stacks)
    }

    fun endHand() {
        raised = due > level
        level = due
    }

    fun refill(seat: Int) {
        busts.remove(seat)
        refilled.add(seat)
    }

    fun goOut(seat: Int) {
        if (over || seat !in left) return
        exits[seat] = busts[seat] ?: Exit(++moment, 0)
    }

    fun finishIfWon(stacks: Map<Int, Long>) {
        if (!over && left.size == 1) finals = stacks.filterKeys { it in left }
    }

    fun stop(stacks: Map<Int, Long>) {
        asking.forEach(::goOut)
        finals = stacks.filterKeys { it in left }
    }

    val places: List<Place> get() {
        val open = asking.minOfOrNull { busts.getValue(it).moment } ?: Int.MAX_VALUE
        fun beats(a: Exit, b: Exit) = a.moment > b.moment || (a.moment == b.moment && a.chips > b.chips)
        val standing = finals.map { (seat, chips) ->
            Place(seat, 1 + finals.values.count { it > chips }, finals.values.count { it == chips } > 1, chips, false)
        }
        return (standing + exits.map { (seat, exit) ->
            val place = if (exit.moment >= open) 0 else 1 + left.size + exits.values.count { beats(it, exit) }
            val tied = place > 0 && exits.values.count { it.moment == exit.moment && it.chips == exit.chips } > 1
            Place(seat, place, tied, 0, true)
        }).sortedWith(compareBy({ it.place }, { it.seat }))
    }
}
