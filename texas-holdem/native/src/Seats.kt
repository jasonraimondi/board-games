package family

import symbols.nonce

class Seat(val number: Int, val token: String = nonce()) {
    var lastSeen = 0L
    fun present(now: Long) = now - lastSeen < 4000
}

class Seats {
    private val byToken = mutableMapOf<String, Seat>()
    val reserved get() = byToken.values.sortedBy { it.number }

    fun identify(token: String?, join: Boolean, now: Long): Seat? {
        val seat = when {
            token != null -> byToken[token] ?: return null
            !join -> return null
            else -> {
                val free = (1..6).firstOrNull { n -> byToken.values.none { it.number == n } } ?: return null
                Seat(free).also { byToken[it.token] = it }
            }
        }
        seat.lastSeen = now
        return seat
    }

    fun leave(seat: Seat) { byToken.remove(seat.token) }
}
