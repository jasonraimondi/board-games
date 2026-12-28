package family

import java.security.SecureRandom

fun deck() = "SHDC".flatMap { suit -> "A23456789TJQK".map { rank -> "$rank$suit" } }

data class Rules(val start: Long = 1000, val small: Long = 5, val big: Long = 10, val minutes: Long = 0)

fun chipMix(total: Long): List<Long> {
    val black = maxOf(0L, (total - 200) / 100)
    val green = maxOf(0L, (total - black * 100 - 50) / 25)
    val rest = total - black * 100 - green * 25
    val red = maxOf(0L, (rest - 10) / 5)
    return listOf(rest - red * 5, red, green, black)
}

class Holdem(initialRevision: Int = 0, private val shuffle: () -> List<String> = { deck().shuffled(SecureRandom()) }) {
    var revision = initialRevision
        private set
    var hand = 0
        private set
    var rules: Rules? = null
        private set
    var betting: Betting? = null
        private set
    var night: Night? = null
        private set
    val blinds get() = night?.blinds ?: (rules ?: Rules()).let { Blinds(it.small, it.big) }
    val stacks = mutableMapOf<Int, Long>()
    val sittingOut = mutableSetOf<Int>()
    private var button = 0
    private var previousBig = 0
    private var holes = emptyMap<Int, List<String>>()
    private var board = emptyList<String>()
    private var exposed = 0
    private val requests = mutableMapOf<Int, Int>()
    private val revealed = mutableSetOf<Int>()
    private var serial = 0

    val idle get() = betting == null
    val community get() = board.take(exposed)
    val action: String get() {
        if (rules == null) return "setup"
        val round = betting ?: return if (night?.over == true) "over" else "deal"
        return when {
            round.payouts.isNotEmpty() -> "end"
            round.actor != 0 -> "betting"
            exposed == 0 -> "flop"
            exposed == 3 -> "turn"
            else -> "river"
        }
    }

    fun reserve(seat: Int) {
        stacks[seat] = rules?.start ?: 0L
        revision++
    }

    fun elapse(millis: Long) {
        if (!idle) night?.elapse(millis)
    }

    fun remove(seat: Int) {
        night?.goOut(seat)
        if (playing(seat) && action != "end") {
            betting!!.forfeit(seat)
            settleIfDone()
        }
        holes = holes - seat
        requests.remove(seat)
        revealed.remove(seat)
        stacks.remove(seat)
        sittingOut.remove(seat)
        night?.finishIfWon(stacks)
        revision++
    }

    fun eligible(seat: Int) = (stacks[seat] ?: 0L) > 0
    fun playing(seat: Int) = seat in holes
    fun peek(seat: Int) = holes[seat].orEmpty()
    private fun won(seat: Int) = seat in betting?.winnings.orEmpty()
    fun shown(seat: Int) = if (seat in revealed || won(seat)) peek(seat) else emptyList()
    fun winningHand(seat: Int) = if (won(seat) && playing(seat) && exposed >= 3) bestHand(peek(seat) + community) else null
    fun request(seat: Int) = requests[seat]
    fun canShow(seat: Int) = exposed == 5 && action == "end" && playing(seat) && seat in betting!!.live &&
        shown(seat).isEmpty() && seat !in requests

    fun chipChoices(seat: Int): List<String> = when {
        rules == null || !idle || stacks[seat] != 0L -> emptyList()
        night != null -> if (seat in night!!.asking) listOf("refill", "out") else emptyList()
        seat in sittingOut -> listOf("refill")
        else -> listOf("refill", "sitout")
    }

    fun act(command: String, expected: Int, present: List<Int> = emptyList()): Boolean {
        if (expected != revision) return false
        val parts = command.split(':')
        val verb = parts.first()
        val seat = parts.getOrNull(1)?.toIntOrNull()
        when {
            verb == "setup" -> {
                if (rules != null || parts.size !in 4..5) return false
                val (start, small, big) = parts.drop(1).map { it.toLongOrNull() ?: return false }
                if (start !in 2L..1_000_000L || big !in 2..start || small !in 1 until big) return false
                val minutes = parts.getOrNull(4)?.toLong() ?: 0
                if (parts.size == 5 && minutes !in 1..120) return false
                val chosen = Rules(start, small, big, minutes)
                rules = chosen
                if (minutes > 0) night = Night(chosen)
                stacks.keys.forEach { stacks[it] = start }
            }
            verb == "out" || (verb == "refill" && night != null) -> {
                val evening = night ?: return false
                if (parts.size != 2 || !idle || seat == null || seat !in evening.asking) return false
                if (verb == "refill") {
                    stacks[seat] = rules!!.start
                    evening.refill(seat)
                } else {
                    evening.goOut(seat)
                    evening.finishIfWon(stacks)
                }
            }
            command == "stop" -> {
                val evening = night ?: return false
                if (!idle || !evening.started || evening.over) return false
                evening.stop(stacks)
            }
            command == "again" -> {
                if (action != "over") return false
                night = Night(rules!!)
                stacks.keys.forEach { stacks[it] = rules!!.start }
            }
            verb == "refill" || verb == "sitout" -> {
                if (night != null || parts.size != 2 || !idle || seat == null || stacks[seat] != 0L) return false
                val start = rules?.start ?: return false
                if (verb == "refill") {
                    stacks[seat] = start
                    sittingOut.remove(seat)
                } else if (!sittingOut.add(seat)) return false
            }
            command.startsWith("show") -> {
                val n = command.removePrefix("show").toIntOrNull() ?: return false
                if (!canShow(n)) return false
                requests[n] = ++serial
            }
            action == "betting" -> {
                if (seat == null || parts.size !in 2..3) return false
                val to = if (parts.size == 3) parts[2].toLongOrNull() ?: return false else null
                if (!betting!!.move(seat, verb, to)) return false
                settleIfDone()
            }
            command != action -> return false
            command == "deal" -> {
                val seats = present.filter(::eligible).distinct().sorted()
                if (seats.size !in 2..6 || !night?.asking.isNullOrEmpty()) return false
                deal(seats)
            }
            command == "end" -> {
                betting = null
                night?.endHand()
                holes = emptyMap()
                board = emptyList()
                exposed = 0
                requests.clear()
                revealed.clear()
                hand++
            }
            else -> {
                exposed = if (exposed == 0) 3 else exposed + 1
                betting!!.nextStreet()
                settleIfDone()
            }
        }
        revision++
        return true
    }

    private fun deal(seats: List<Int>) {
        night?.deal(stacks)
        val cards = shuffle()
        holes = seats.zip(cards.chunked(2)).toMap()
        board = cards.drop(2 * seats.size).take(5)
        button = if (seats.size == 2 && previousBig in seats) previousBig
            else seats.firstOrNull { it > button } ?: seats.first()
        val round = Betting(stacks, seats, button, blinds.small, blinds.big)
        betting = round
        previousBig = round.bigBlind
        hand++
    }

    private fun settleIfDone() {
        val round = betting!!
        if (round.actor != 0) return
        if (round.live.size == 1) round.pay(emptyMap())
        else if (exposed == 5) round.pay(round.live.associateWith { bestFive(peek(it) + community) })
        if (round.payouts.isNotEmpty()) night?.settle(stacks)
    }

    fun reply(seat: Int, expected: Int, request: Int, show: Boolean): Boolean {
        if (expected != hand || requests[seat] != request) return false
        requests.remove(seat)
        if (show) revealed.add(seat)
        revision++
        return true
    }
}
