package family

import java.text.Normalizer
import symbols.nonce

// Only characters in the Godot fallback font, so Board can draw every accepted name.
private val NAME = Regex("[ -~\\u00a1-\\u00ac\\u00ae-\\u017f\\u01a0\\u01a1\\u01af\\u01b0\\u0386\\u0388-\\u038a\\u038c" +
    "\\u038e-\\u03a1\\u03a3-\\u03ce\\u0400-\\u0481\\u048a-\\u0513\\u1ea0-\\u1ef9\\u2018\\u2019]{0,12}")

class Seat(val number: Int, val token: String = nonce()) {
    var lastSeen = 0L
    var accepted: Pair<Int, String>? = null
    var name = ""
        private set

    fun rename(text: String): Boolean {
        val clean = Normalizer.normalize(text, Normalizer.Form.NFC).trim()
        if (!NAME.matches(clean)) return false
        name = clean
        return true
    }

    fun present(now: Long) = now - lastSeen < 4000
}

class Seats {
    private val byToken = mutableMapOf<String, Seat>()
    private val removed = mutableSetOf<String>()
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

    fun remove(seat: Seat) {
        leave(seat)
        removed.add(seat.token)
    }

    fun wasRemoved(token: String?) = token in removed
}
