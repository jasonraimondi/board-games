package family

class Contribution {
    var street = 0L
    var total = 0L
    var refund = 0L
    var folded = false
    var actedAt: Long? = null
}

data class Payout(val amount: Long, val awards: Map<Int, Long>)

class Betting(
    val stacks: MutableMap<Int, Long>,
    private val seats: List<Int>,
    val button: Int,
    small: Long,
    private val big: Long
) {
    val entries = seats.associateWith { Contribution() }
    private fun after(n: Int) = seats.filter { it > n } + seats.filter { it <= n }
    val smallBlind = if (seats.size == 2) button else after(button).first()
    val bigBlind = after(smallBlind).first()
    val live get() = seats.filterNot { entries.getValue(it).folded }
    private val able get() = live.filter { stacks.getValue(it) > 0 }
    val payouts = mutableListOf<Payout>()
    val winnings: Map<Int, Long> get() = buildMap {
        for (pot in payouts) for ((seat, amount) in pot.awards) put(seat, getOrDefault(seat, 0L) + amount)
    }
    val pot get() = if (payouts.isEmpty()) entries.values.sumOf { it.total } else 0L
    var actor = 0
        private set
    private var high = big
    private var increment = big
    private val target get() = if (able.size > 1) high else live.maxOf { entries.getValue(it).street }
    val call get() = if (actor == 0) 0L else minOf(stacks.getValue(actor), target - entries.getValue(actor).street)
    val maxTo get() = if (actor == 0) 0L else entries.getValue(actor).street + stacks.getValue(actor)
    private val canRaise: Boolean get() {
        if (actor == 0 || maxTo <= high) return false
        if (able.none { it != actor && entries.getValue(it).street + stacks.getValue(it) > high }) return false
        val last = entries.getValue(actor).actedAt ?: return true
        return high - last >= increment
    }
    val minTo get() = high + increment
    val choices: List<String> get() = buildList {
        if (actor == 0) return@buildList
        add("fold")
        add(if (call == 0L) "check" else "call")
        if (canRaise && maxTo >= minTo) add(if (high == 0L) "bet" else "raise")
        if (canRaise || call == stacks.getValue(actor)) add("allin")
    }

    init {
        commit(smallBlind, minOf(small, stacks.getValue(smallBlind)))
        commit(bigBlind, minOf(big, stacks.getValue(bigBlind)))
        advance(bigBlind)
    }

    private fun commit(n: Int, amount: Long) {
        stacks[n] = stacks.getValue(n) - amount
        entries.getValue(n).apply {
            street += amount
            total += amount
        }
    }

    private fun mustAct(n: Int): Boolean {
        val entry = entries.getValue(n)
        return n in able && (entry.street < target || (able.size > 1 && entry.actedAt == null))
    }

    private fun advance(previous: Int) {
        actor = after(previous).firstOrNull(::mustAct) ?: 0
        if (actor != 0) return
        val leaders = entries.keys.sortedByDescending { entries.getValue(it).street }
        val first = entries.getValue(leaders[0])
        val unmatched = first.street - entries.getValue(leaders[1]).street
        if (unmatched > 0 && !first.folded) {
            commit(leaders[0], -unmatched)
            first.refund += unmatched
        }
    }

    fun move(seat: Int, command: String, to: Long? = null): Boolean {
        if (seat != actor || command !in choices) return false
        val sized = command == "bet" || command == "raise"
        if (sized != (to != null) || (to != null && to !in minTo..maxTo)) return false
        val entry = entries.getValue(seat)
        when (command) {
            "fold" -> entry.folded = true
            "call" -> commit(seat, call)
            "allin" -> commit(seat, stacks.getValue(seat))
            "bet", "raise" -> commit(seat, requireNotNull(to) - entry.street)
        }
        if (entry.street > high) {
            increment = maxOf(increment, entry.street - high)
            high = entry.street
        }
        entry.actedAt = entry.street
        advance(seat)
        return true
    }

    fun forfeit(seat: Int) {
        entries.getValue(seat).folded = true
        if (actor != 0 && !mustAct(actor)) advance(actor)
    }

    fun nextStreet() {
        check(actor == 0 && payouts.isEmpty())
        entries.values.forEach { it.street = 0; it.actedAt = null }
        high = 0
        increment = big
        advance(button)
    }

    fun pay(scores: Map<Int, Int>) {
        check(actor == 0 && payouts.isEmpty())
        val chips = pot
        var previous = 0L
        val order = after(button).filter { it in live }
        val levels = live.map { entries.getValue(it).total }.distinct().sorted()
        for (level in levels) {
            val eligible = order.filter { entries.getValue(it).total >= level }
            val cap = if (level == levels.last()) Long.MAX_VALUE else level
            val amount = entries.values.sumOf { it.total.coerceIn(previous, cap) - previous }
            previous = level
            val winners = if (eligible.size == 1) eligible else {
                val best = eligible.maxOf { scores.getValue(it) }
                eligible.filter { scores.getValue(it) == best }
            }
            val awards = winners.mapIndexed { index, n ->
                n to (amount / winners.size + if (index < amount % winners.size) 1 else 0)
            }.toMap()
            payouts.add(Payout(amount, awards))
        }
        check(chips == payouts.sumOf { it.awards.values.sum() })
        for (pot in payouts) for ((seat, amount) in pot.awards) stacks[seat] = stacks.getValue(seat) + amount
    }
}
