package pokemon

import java.security.SecureRandom
import java.text.Normalizer
import java.util.Base64

private val random = SecureRandom()

fun nonce(): String = Base64.getUrlEncoder().withoutPadding()
    .encodeToString(ByteArray(24).also(random::nextBytes))

// Only characters in the Godot fallback font, so Board can draw every accepted name.
private val NAME = Regex("[ -~\\u00a1-\\u00ac\\u00ae-\\u017f\\u01a0\\u01a1\\u01af\\u01b0\\u0386\\u0388-\\u038a\\u038c" +
    "\\u038e-\\u03a1\\u03a3-\\u03ce\\u0400-\\u0481\\u048a-\\u0513\\u1ea0-\\u1ef9\\u2018\\u2019]{0,12}")

class Seat(var player: Int, val token: String = nonce()) {
    var lastSeen = 0L
    var accepted: String? = null

    fun present(now: Long) = now - lastSeen < 4000
}

class Seats {
    private val byToken = mutableMapOf<String, Seat>()
    private val released = mutableSetOf<String>()
    private val names = mutableListOf("", "")

    operator fun get(player: Int) = byToken.values.find { it.player == player }

    fun name(player: Int) = names[player]

    fun rename(player: Int, text: String): Boolean {
        val clean = Normalizer.normalize(text, Normalizer.Form.NFC).trim()
        if (!NAME.matches(clean)) return false
        names[player] = clean
        return true
    }

    fun identify(token: String?, join: Boolean, now: Long): Seat? {
        val seat = when {
            token != null -> byToken[token] ?: return null
            !join -> return null
            else -> {
                val free = (0..1).firstOrNull { this[it] == null } ?: return null
                Seat(free).also { byToken[it.token] = it }
            }
        }
        seat.lastSeen = now
        return seat
    }

    fun swap() {
        byToken.values.forEach { it.player = 1 - it.player }
        names.reverse()
    }

    fun forgetAnswers() { byToken.values.forEach { it.accepted = null } }

    fun release(player: Int): Boolean {
        val seat = this[player] ?: return false
        byToken.remove(seat.token)
        released.add(seat.token)
        return true
    }

    fun wasReleased(token: String?) = token in released
}
