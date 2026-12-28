package pokemon

import java.security.SecureRandom
import kotlinx.serialization.encodeToString

class Reply(val status: Int, val body: String = "", val cookie: String? = null)

class Match(
    private val book: CardBook,
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val newGame: (List<List<CardDef>>, Long) -> Engine = { decks, seed -> Game(decks, Dice(seed)) },
    saved: Save? = null
) {
    val code = saved?.code ?: nonce()
    var notice: Notice? = null
    private val seats = if (saved == null) Seats() else Seats(saved.names, saved.seats, saved.released)
    private var decks = saved?.decks ?: DECKS
    private var game: Engine? = null
    private var record: SavedGame? = null
    private var aim: Aim? = null
    private var aims = 0

    init {
        val old = saved?.game
        if (old != null) when {
            saved.version != ENGINE_VERSION -> notice = Notice.OtherVersion
            !resume(old) -> notice = Notice.Damaged
        }
    }

    fun save() = Save(ENGINE_VERSION, code, decks, seats.names, seats.saved(), seats.released, record)

    fun board(): String {
        dropLostAim()
        return json.encodeToString(boardView(players(), game, aim, notice))
    }

    fun act(command: String): Boolean {
        dropLostAim()
        val words = command.split(' ')
        val numbers = words.drop(1).map(String::toIntOrNull)
        return when (words.first()) {
            "start" -> start()
            "swap-sides" -> inLobby { seats.swap() }
            "swap-decks" -> inLobby { decks = decks.reversed() }
            "answer" -> answerOnBoard(numbers.firstOrNull(), words.drop(2))
            "target" -> target(numbers.firstOrNull(), numbers.getOrNull(1))
            "release" -> numbers.firstOrNull()?.let(seats::release) ?: false
            "rematch" -> rematch()
            else -> false
        }
    }

    fun phone(action: String, token: String?, text: String = ""): Reply {
        dropLostAim()
        val joining = action == "join"
        val released = seats.wasReleased(token)
        if (released && !joining) return Reply(410)
        val newcomer = joining && (token == null || released)
        val seat = seats.identify(token.takeUnless { released }, joining, clock())
            ?: return Reply(if (released) 410 else if (newcomer) 409 else 403)
        val status = when (action) {
            "join", "status" -> 200
            "name" -> if (seats.rename(seat.player, text)) 200 else 422
            "answer" -> answer(seat, text)
            "aim" -> aim(seat, text)
            "rematch" -> if (rematch()) 200 else 409
            else -> 403
        }
        if (status != 200) return Reply(status)
        return Reply(200, json.encodeToString(phoneView(seat.player, players(), game, aim)), if (newcomer) seat.token else null)
    }

    private fun inLobby(change: () -> Unit): Boolean {
        if (game != null) return false
        change()
        return true
    }

    private fun start() = (0..1).all { seats[it] != null } && inLobby(::deal)

    private fun rematch(): Boolean {
        if (game?.state?.result == null) return false
        deal()
        return true
    }

    private fun deal() {
        val seed = SecureRandom().nextLong()
        val dealt = newGame(decks.map(book::deck), seed)
        game = dealt
        record = SavedGame(seed, emptyList(), dealt.state.fingerprint())
        aim = null
        notice = null
        // Ask IDs start again with a new game, so an old answer could pass for a resend of a new one.
        seats.forgetAnswers()
    }

    private fun resume(old: SavedGame): Boolean {
        val replay = try {
            newGame(decks.map(book::deck), old.seed).takeIf { game ->
                old.answers.all { game.answer(it.ask, it.player, it.picks) } && game.state.fingerprint() == old.check
            }
        } catch (_: Exception) {
            null
        }
        game = replay
        record = old.takeIf { replay != null }
        return replay != null
    }

    private fun answer(seat: Seat, text: String): Int {
        if (text == seat.accepted) return 200
        val words = text.split(' ')
        val picks = words.drop(1)
        val ask = openAsk(words.first().toIntOrNull())?.takeIf { it.player == seat.player } ?: return 409
        val boardOnly = ask.options - ask.onPhone().toSet()
        if (boardOnly.any { it.key in picks }) return 403
        if (!accept(ask, picks)) return 422
        seat.accepted = text
        return 200
    }

    private fun answerOnBoard(id: Int?, picks: List<String>): Boolean {
        val ask = openAsk(id) ?: return false
        return picks.isNotEmpty() && ask.onBoard().map { it.key }.containsAll(picks) && accept(ask, picks)
    }

    private fun target(id: Int?, pokemon: Int?): Boolean {
        val aimed = aim?.takeIf { it.id == id } ?: return false
        val ask = openAsk(aimed.ask) ?: return false
        val play = ask.options.find { it is Play && it.card == aimed.card && it.target != null && it.target == pokemon }
        return play != null && accept(ask, listOf(play.key))
    }

    private fun aim(seat: Seat, text: String): Int {
        val words = text.split(' ')
        val ask = openAsk(words.first().toIntOrNull())?.takeIf { it.player == seat.player } ?: return 409
        if (words.size == 1) {
            aim = null
            return 200
        }
        val card = words[1].toIntOrNull()
        if (words.size > 2 || card == null || ask.targets(card).isEmpty()) return 422
        aim = Aim(++aims, seat.player, ask.id, card)
        return 200
    }

    private fun openAsk(id: Int?) = game?.state?.asks?.find { it.id == id }

    private fun accept(ask: Ask, picks: List<String>): Boolean {
        val engine = game!!
        if (!engine.answer(ask.id, ask.player, picks)) return false
        aim = null
        record = record!!.let {
            it.copy(answers = it.answers + Answer(ask.id, ask.player, picks), check = engine.state.fingerprint())
        }
        return true
    }

    private fun dropLostAim() {
        aim = aim?.takeIf { seats[it.player]?.present(clock()) == true }
    }

    private fun players(): List<PlayerView> {
        val now = clock()
        return decks.mapIndexed { player, deck ->
            val seat = seats[player]
            PlayerView(seats.name(player), deck, seat != null, seat?.present(now) ?: false)
        }
    }
}
