package symbols

import java.security.SecureRandom
import java.util.Base64

private val random = SecureRandom()

fun nonce(): String = Base64.getUrlEncoder().withoutPadding()
    .encodeToString(ByteArray(24).also(random::nextBytes))

class Seat(val number: Int, val symbol: String, val token: String = nonce())

class Table {
    private val symbols = listOf("★", "◆", "●", "▲", "☀", "☂").shuffled(random)
    private val seats = mutableMapOf<String, Seat>()

    @Synchronized fun numbers() = seats.values.map { it.number }.sorted().toIntArray()

    @Synchronized fun leave(token: String) = seats.remove(token) != null

    @Synchronized fun join(token: String?): Seat? {
        if (token != null) return seats[token]
        val index = symbols.indices.firstOrNull { index ->
            seats.values.none { it.number == index + 1 }
        } ?: return null
        return Seat(index + 1, symbols[index]).also { seats[it.token] = it }
    }
}
