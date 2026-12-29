package pokemon

import java.security.SecureRandom
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString

@Serializable
class DeckView(val name: String, val energy: List<Energy>)

fun CardBook.deckViews() = DECKS.map { name ->
    DeckView(name, deck(name).filter { it.isBasicEnergy }.mapNotNull { it.type }.distinct().sorted())
}

class Reply(val status: Int, val body: String = "", val cookie: String? = null)

const val PATIENCE = 600L

private val NO_CHOICES = listOf<String?>(null, null)

class Match(
    private val book: CardBook,
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val newGame: (List<List<CardDef>>, Long) -> Engine = { decks, seed -> Game(decks, Dice(seed)) },
    saved: Save? = null
) {
    val code = saved?.code ?: nonce()
    var notice: Notice? = null
    private val seats = if (saved == null) Seats() else Seats(saved.names, saved.seats, saved.released)
    /** What each side chose in the lobby. Null is not chosen yet, or for the computer a surprise. */
    private var choices = saved?.choices ?: NO_CHOICES
    private var decks = saved?.decks.orEmpty()
    private var computer = saved?.computer
    private var game: Engine? = null
    private var record: SavedGame? = null
    private var aim: Aim? = null
    private var aims = 0
    private var pondered: Engine? = null

    init {
        val old = saved?.game
        if (old != null) when {
            saved.version != ENGINE_VERSION -> notice = Notice.OtherVersion
            !resume(old) -> notice = Notice.Damaged
        }
    }

    fun save() = Save(ENGINE_VERSION, code, decks, seats.names, seats.saved(), seats.released, record, computer, choices)

    fun board(): String {
        dropLostAim()
        val view = boardView(players(), game, aim, notice)
        // Board offers every option of an ask to whoever touches it, and nobody may answer for the computer.
        return json.encodeToString(view.copy(asks = view.asks.map { if (it.player == computer) it.copy(options = emptyList()) else it }))
    }

    /** Finds the computer's next answer without touching this match, so that it can run while the phones are served. Null if nobody waits for it. */
    fun thought(): (() -> Answer)? {
        val state = game?.state ?: return null
        val ask = state.asks.find { it.player == computer } ?: return null
        val brain = Computer(decks.map(book::deck), ask.player, PATIENCE)
        pondered = game
        return {
            // A poor answer is better than a match that waits forever for a computer that failed.
            val picks = try { brain.decide(state) } catch (_: Exception) { ask.options.take(ask.min).map { it.key } }
            Answer(ask.id, ask.player, picks)
        }
    }

    fun answerForComputer(answer: Answer): Boolean {
        // Ask IDs start again with a new game, so a thought about an ended match could pass for one about this match.
        if (pondered !== game) return false
        val ask = openAsk(answer.ask)?.takeIf { it.player == computer } ?: return false
        return accept(ask, answer.picks)
    }

    fun act(command: String): Boolean {
        dropLostAim()
        val words = command.split(' ')
        val numbers = words.drop(1).map(String::toIntOrNull)
        return when (words.first()) {
            "start" -> start()
            "swap-sides" -> swapSides()
            "computer" -> seatComputer(numbers.firstOrNull())
            "answer" -> answerOnBoard(numbers.firstOrNull(), words.drop(2))
            "target" -> target(numbers.firstOrNull(), numbers.getOrNull(1))
            "release" -> numbers.firstOrNull()?.let(::release) ?: false
            "rematch" -> rematch()
            "change-decks" -> changeDecks()
            "end-match" -> endMatch()
            else -> false
        }
    }

    fun phone(action: String, token: String?, text: String = ""): Reply {
        dropLostAim()
        val joining = action == "join"
        val released = seats.wasReleased(token)
        if (released && !joining) return Reply(410)
        val newcomer = joining && (token == null || released)
        if (newcomer && game == null && (0..1).none { seats[it] == null && it != computer }) dismissComputer()
        val seat = seats.identify(token.takeUnless { released }, joining, clock(), computer)
            ?: return Reply(if (released) 410 else if (newcomer) 409 else 403)
        val status = when (action) {
            "join", "status" -> 200
            "name" -> if (seats.rename(seat.player, text)) 200 else 422
            "answer" -> answer(seat, text)
            "aim" -> aim(seat, text)
            "rematch" -> if (rematch()) 200 else 409
            "change-decks" -> if (changeDecks()) 200 else 409
            "start" -> if (start()) 200 else 409
            "swap-sides" -> if (swapSides()) 200 else 409
            "computer" -> if (seatComputer(text.toIntOrNull())) 200 else 409
            "deck" -> chooseDeck(seat, text)
            else -> 403
        }
        if (status != 200) return Reply(status)
        return Reply(200, json.encodeToString(phoneView(seat.player, players(), game, aim, choices[seat.player], computer?.let(choices::get))), if (newcomer) seat.token else null)
    }

    private fun inLobby(change: () -> Unit): Boolean {
        if (game != null) return false
        change()
        return true
    }

    private fun swapSides() = inLobby {
        seats.swap()
        choices = choices.reversed()
        computer = computer?.let { 1 - it }
    }

    /** Gives [side] to the computer if a person sits on the other side and it is free, or no side if it is null. */
    private fun seatComputer(side: Int?) = (side == null || side in 0..1 && seats[side] == null && seats[1 - side] != null) &&
        inLobby {
            if (side != computer) dismissComputer()
            computer = side
        }

    private fun dismissComputer() {
        computer?.let { choose(it, null) }
        computer = null
    }

    private fun choose(side: Int, deck: String?) {
        choices = choices.mapIndexed { i, old -> if (i == side) deck else old }
    }

    private fun chooseDeck(seat: Seat, text: String): Int {
        val side = text.substringBefore(' ').toIntOrNull()
        val name = text.substringAfter(' ', "")
        if (side == null || side != seat.player && side != computer) return 422
        if (name !in DECKS && !(side == computer && name.isEmpty())) return 422
        return if (inLobby { choose(side, name.ifEmpty { null }) }) 200 else 409
    }

    private fun release(player: Int): Boolean {
        if (!seats.release(player)) return false
        // The next phone may be another person's.
        inLobby { choose(player, null) }
        return true
    }

    private fun ready(side: Int) = side == computer || seats[side] != null && choices[side] != null

    private fun start() = (0..1).all(::ready) && inLobby {
        deal(choices.map { it ?: DECKS[SecureRandom().nextInt(DECKS.size)] })
    }

    private fun rematch(): Boolean {
        if (game?.state?.result == null) return false
        deal(decks)
        return true
    }

    private fun changeDecks() = game?.state?.result != null && endMatch()

    private fun endMatch(): Boolean {
        if (game == null) return false
        game = null
        record = null
        aim = null
        decks = emptyList()
        choices = choices.mapIndexed { side, deck -> deck.takeIf { side == computer } }
        return true
    }

    private fun deal(decks: List<String>) {
        this.decks = decks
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
        if (!accept(ask, picks)) return 422
        seat.accepted = text
        return 200
    }

    private fun answerOnBoard(id: Int?, picks: List<String>): Boolean {
        val ask = openAsk(id)?.takeIf { it.player != computer } ?: return false
        val offered = ask.onBoard().associate { ask.boardKey(it, game!!.cards) to it.key }
        return picks.isNotEmpty() && offered.keys.containsAll(picks) && accept(ask, picks.map(offered::getValue))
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
        return choices.mapIndexed { player, deck ->
            val seat = seats[player]
            if (player == computer) PlayerView(COMPUTER, chosen = true, joined = true, present = true)
            else PlayerView(seats.name(player), deck != null, seat != null, seat?.present(now) ?: false)
        }
    }
}
