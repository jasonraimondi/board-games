package pokemon

import java.security.SecureRandom
import kotlinx.serialization.encodeToString

class Reply(val status: Int, val body: String = "", val cookie: String? = null)

class Match(
    private val book: CardBook,
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val newGame: (List<List<CardDef>>) -> Engine = { Game(it, Dice(SecureRandom().nextLong())) }
) {
    private val seats = Seats()
    private var decks = DECKS
    private var game: Engine? = null
    private var aim: Aim? = null

    fun board(): String = json.encodeToString(boardView(players(), game, aim))

    fun act(command: String): Boolean {
        if (game != null) return false
        when (command) {
            "start" -> {
                if ((0..1).any { seats[it] == null }) return false
                game = newGame(decks.map(book::deck))
            }
            "swap-sides" -> seats.swap()
            "swap-decks" -> decks = decks.reversed()
            else -> return false
        }
        return true
    }

    fun phone(action: String, token: String?, text: String = ""): Reply {
        val joining = action == "join"
        val released = seats.wasReleased(token)
        if (released && !joining) return Reply(410)
        val newcomer = joining && (token == null || released)
        val seat = seats.identify(token.takeUnless { released }, joining, clock())
            ?: return Reply(if (newcomer) 409 else 403)
        when (action) {
            "join", "status" -> Unit
            "name" -> if (!seat.rename(text)) return Reply(422)
            else -> return Reply(403)
        }
        return Reply(200, json.encodeToString(phoneView(seat.player, players(), game, aim)), if (newcomer) seat.token else null)
    }

    private fun players(): List<PlayerView> {
        val now = clock()
        return decks.mapIndexed { player, deck ->
            val seat = seats[player]
            PlayerView(seat?.name.orEmpty(), deck, seat != null, seat?.present(now) ?: false)
        }
    }
}
