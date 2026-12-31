package isle

import kotlin.random.Random
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

/** The table on Board is a viewer too. */
private const val BOARD = -1

/**
 * Reads what the table and each phone get at every step of whole games. Then it changes everything that this viewer may not know,
 * and reads again: any difference is a clue to a secret.
 */
class SecretTest {
    private val random = Random(5)
    private var compared = 0

    private fun read(table: Table, viewer: Int) = if (viewer == BOARD) table.boardView() else table.phone("token $viewer").body

    /** The players at the places in `phones` have phones, the others play with open cards. */
    private fun table(players: Int, phones: Set<Int>): Table {
        val state = Json.parseToJsonElement(Table().state()).jsonObject
        val seats = JsonArray((0 until players).map { place ->
            buildJsonObject {
                put("place", place)
                put("token", if (place in phones) "token $place" else null)
                put("taps", JsonArray(emptyList()))
            }
        })
        return Table(JsonObject(state + mapOf("seats" to seats)).toString()).also { assertEquals(Result.DONE, it.act("start")) }
    }

    /** The first difference in whole games, or null. */
    private fun firstClue(games: Int, read: (Table, Int) -> String = ::read): String? {
        repeat(games) { index ->
            val players = 3 + index % 2
            val phones = listOf(setOf(0, 1), setOf(0, 1, 2, 3), setOf(2))[index % 3].filter { it < players }.toSet()
            val table = table(players, phones)
            val bot = Bot(Random(index), isWild = index % 5 == 4)
            var steps = 0
            // A wild game can take very long, and shows nothing new after this.
            while (table.game.phase != Phase.OVER && steps++ < 3000) {
                val (player, command) = bot.step(table.game)
                for (viewer in phones + BOARD) {
                    val one = Table(table.state())
                    val other = Table(table.state())
                    changeSecrets(other.game, viewer, phones)
                    compared++
                    val (text, changed) = read(one, viewer) to read(other, viewer)
                    if (text != changed) return "game $index, viewer $viewer, before $command: ${difference(text, changed)}"
                    for (probe in forbidden(table, viewer, phones)) {
                        val (text, changed) = answer(one, viewer, probe.first, probe.second) to answer(other, viewer, probe.first, probe.second)
                        if (text != changed) return "game $index, viewer $viewer, refusal of $probe: ${difference(text, changed)}"
                    }
                    if (viewer == player || viewer == BOARD && player !in phones) {
                        val (text, changed) = answer(one, viewer, player, command) to answer(other, viewer, player, command)
                        if (text != changed) return "game $index, viewer $viewer, answer to $command: ${difference(text, changed)}"
                    }
                }
                val status = if (player in phones) table.phone("token $player", command, secret(12)).status else table.act("play:$player:$command").status
                assertEquals(command, 200, status)
            }
            if (table.game.phase == Phase.OVER) for (viewer in phones + BOARD) clueAtTheEnd(table, viewer, phones)?.let { return it }
        }
        return null
    }

    private fun difference(one: String, other: String): String {
        val start = maxOf(0, one.commonPrefixWith(other).length - 60)
        return "${one.drop(start).take(120)} | ${other.drop(start).take(120)}"
    }

    /** What a player gets back from a step without chance or a new secret. Moving the bandit can rob the only neighbor at once. A supply trade only says whether it was possible. */
    private fun answer(table: Table, viewer: Int, player: Int, command: String): String {
        val word = command.substringBefore(':')
        if (word in setOf("roll", "tile", "steal", "choose", "seize")) return ""
        val result: Any = if (viewer == BOARD) table.act("play:$player:$command") else table.phone("token $viewer", command, "a tap of a phone").status
        // The end shows everybody's Hidden Points.
        return if (word == "trade" || word == "buy" || table.game.phase == Phase.OVER) "$result" else "$result ${read(table, viewer)}"
    }

    /** Commands that this viewer may not give now: for a card of a secret hand from the table, and out of turn from a phone. */
    private fun forbidden(table: Table, viewer: Int, phones: Set<Int>): List<Pair<Int, String>> {
        val turn = table.game.turn
        if (if (viewer == BOARD) turn !in phones else turn == viewer) return emptyList()
        val step = table.game.step
        val cards = Action.entries.map { "action:$step:${it.ordinal}" } + "take:$step:1,1,0,0,0"
        return (if (viewer == BOARD) cards else cards + "buy:$step" + "seize:$step:2").map { (if (viewer == BOARD) turn else viewer) to it }
    }

    private fun changeSecrets(game: Game, viewer: Int, phones: Set<Int>) {
        val hidden = (0 until game.players).filter { if (viewer == BOARD) it in phones else it != viewer }
        repeat(12) {
            val player = hidden.random(random)
            val from = random.nextInt(5)
            val to = random.nextInt(5)
            // Whether the supply has none, one or more of a resource is no secret.
            if (from != to && game.hands[player][from] > 0 && game.supply(from) > 1 && game.supply(to) > 2) {
                game.hands[player] = game.hands[player].less(only(from, 1)).more(only(to, 1))
            }
        }
        changeActions(game, hidden)
        fun knows(player: Int) = player !in hidden
        for (player in 0 until game.players) game.changes[player]?.let {
            val isKnown = if (viewer == BOARD) knows(player) && knows(it.with) else knows(player)
            if (!isKnown) game.changes[player] = it.copy(give = it.give.turned(), get = it.get.turned())
        }
        game.offer = game.offer?.let { offer ->
            val isHeard = viewer != BOARD || phones.size < game.players
            val answers = offer.answers.map {
                if (!it.isCounter || knows(game.turn) || knows(it.player)) it else it.copy(give = it.give!!.turned(), get = it.get!!.turned())
            }
            if (isHeard) offer.copy(answers = answers) else offer.copy(give = offer.give.turned(), get = offer.get.turned(), answers = answers)
        }
    }

    /** Deals the unknown action cards again, but nobody gets enough Hidden Points to win: that player would have shown them. */
    private fun changeActions(game: Game, hidden: List<Int>) {
        val counts = hidden.map { game.actions[it].size }
        val wins = hidden.map { game.total(it) >= GOAL }
        val unknown = game.stack + hidden.flatMap { game.actions[it] }
        do {
            var rest = unknown.shuffled(random)
            for ((index, player) in hidden.withIndex()) {
                game.actions[player] = rest.take(counts[index])
                rest = rest.drop(counts[index])
            }
            game.stack = rest
        } while (hidden.map { game.total(it) >= GOAL } != wins)
    }

    /** At the end, Hidden Points lie open and the other cards do not. */
    private fun clueAtTheEnd(table: Table, viewer: Int, phones: Set<Int>): String? {
        val other = Table(table.state())
        for (player in 0 until table.game.players) if (if (viewer == BOARD) player in phones else player != viewer) {
            other.game.actions[player] = other.game.actions[player].map { if (it == Action.HIDDEN_POINT) it else Action.entries[(it.ordinal + 1) % 4] }
        }
        val (text, changed) = read(Table(table.state()), viewer) to read(other, viewer)
        return if (text == changed) null else "at the end, viewer $viewer: ${difference(text, changed)}"
    }

    private fun Cards.turned() = drop(1) + first()

    @Test fun nobodyGetsAClueToASecretHand() {
        assertNull(firstClue(12))
        println("Compared $compared texts of the table and the phones")
        assertTrue(compared > 5000)
    }

    @Test fun everyLeakIsFound() {
        val leaks = mapOf<String, (Table, Int) -> Any>(
            "the hands" to { table, _ -> table.game.hands },
            "one kind of card" to { table, _ -> table.game.hands.map { it[2] } },
            "who can pay for a path" to { table, _ -> table.game.hands.indices.map { table.game.canPay(it, Kind.PATH) } },
            "how many cards the supply has" to { table, _ -> (0..4).map(table.game::supply) },
            "which card was stolen" to { table, _ -> table.game.changes.toList() },
            "the action cards" to { table, _ -> table.game.actions },
            "the next card of the stack" to { table, _ -> table.game.stack.first() },
            "the points with Hidden Points" to { table, _ -> (0 until table.game.players).map(table.game::total) },
            "who can play a Guard" to { table, _ -> table.game.canPlay(Action.GUARD) },
            "a counter-offer" to { table, _ -> table.game.offer?.answers.toString() },
            "whether the wanted cards are there" to { table, _ -> table.game.offer?.let { offer -> table.game.hands.map { it.holds(offer.get) } }.toString() }
        )
        for ((what, leak) in leaks) assertNotNull(what, firstClue(6) { table, viewer -> read(table, viewer) + leak(table, viewer) })
    }
}
