package pokemon

import java.io.File
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

/** Each card with its own number, so that JSON made from these shows which physical cards it names. */
fun marked(cards: List<CardDef>) = cards.mapIndexed { card, face -> face.copy(number = "#$card") }

fun assertOnlyVisibleCards(name: String, state: State, board: String, phones: List<String>) {
    fun numbers(pattern: String, text: String) = Regex(pattern).findAll(text).map { it.groupValues[1].toInt() }.toSet()
    val setup = state.phase == Phase.Setup
    fun stacks(side: Side) = side.inPlay().flatMap { it.stack }
    val public = state.sides.flatMap { it.discard + if (setup) emptyList() else stacks(it) }.toSet()
    assertEquals(name, public, numbers("#(\\d+)", board))
    val physical = "\"(?:key\":\"(?:card|play):|from\":|id\":(?=\\d+,\"card\":\"#\\d+\"\\}))(\\d+)"
    val finders = state.asks.filter { it.kind == Kind.Find }.map { it.player }
    assertTrue(name, finders.flatMap { state.sides[it].discard }.containsAll(numbers(physical, board)))
    for ((player, body) in phones.withIndex()) {
        val own = state.sides[player]
        val asked = state.asks.filter { it.player == player }
        val fetched = asked.filter { it.kind == Kind.Fetch }.flatMap { it.options }.filterIsInstance<PickCard>().map { it.card }
        assertTrue("$name $player", own.deck.containsAll(fetched))
        val searched = if (asked.any { it.kind == Kind.Search }) own.deck else fetched
        assertEquals("$name $player", public + own.hand + stacks(own) + asked.flatMap { it.shown } + searched, numbers("#(\\d+)", body))
        val named = numbers(physical, body)
        assertTrue("$name $player", named.containsAll(own.hand))
        assertTrue("$name $player", (own.hand + own.discard + searched).containsAll(named))
    }
}

class SamplesTest {
    private val pretty = Json(json) { prettyPrint = true }

    private fun players(moment: Moment) = listOf(
        PlayerView("Ash", "Overgrowth", joined = true, present = true),
        if (moment.state == null) PlayerView("", "Brushfire", joined = false, present = false)
        else PlayerView("Misty", "Brushfire", joined = true, present = true)
    )

    private fun views(moment: Moment, state: State? = moment.state): Pair<BoardView, List<PhoneView>> {
        val engine = state?.let { Rehearsal(listOf(it)) }
        val players = players(moment)
        return boardView(players, engine, moment.aim) to
            players.indices.filter { players[it].joined }.map { phoneView(it, players, engine, moment.aim) }
    }

    @Test fun committedSamplesMatchTheViews() {
        for (moment in MOMENTS) {
            val (board, phones) = views(moment)
            val sample = buildJsonObject {
                put("board", json.encodeToJsonElement(board))
                put("phones", json.encodeToJsonElement(phones))
            }
            assertCommitted(moment.name, sample)
        }
        assertCommitted("cards", json.encodeToJsonElement(BOOK.cards))
    }

    private fun assertCommitted(name: String, sample: JsonElement) {
        val file = File("../../tests/samples/$name.json")
        if (System.getenv("WRITE_SAMPLES") == "1") file.writeText(pretty.encodeToString(sample) + "\n")
        assertEquals(name, Json.parseToJsonElement(file.readText()), sample)
    }

    @Test fun everyMomentHoldsBothWholeDecks() {
        for (moment in MOMENTS) for ((player, side) in moment.state?.sides.orEmpty().withIndex()) {
            val inPlay = side.inPlay().flatMap { it.stack + it.energy + it.plusPower + it.defenders }
            val all = side.deck + side.hand + side.prizes.filterNotNull() + side.discard + inPlay
            assertEquals("${moment.name} $player", List(60) { it + 60 * player }, all.sorted())
        }
    }

    @Test fun hiddenCardsNeverChangeWhatOthersSee() {
        for (moment in MOMENTS) {
            val state = moment.state ?: continue
            val (board, phones) = views(moment)
            for (player in 0..1) {
                val side = state.sides[player]
                val known = state.asks.any { it.shown.isNotEmpty() }
                val hidden = side.deck + side.prizes.filterNotNull() + if (known) emptyList() else side.hand
                val moved = hidden.drop(1) + hidden.first()
                val swap = hidden.zip(moved).toMap()
                fun trade(cards: List<Int>) = cards.map { swap[it] ?: it }
                val facedown = state.phase == Phase.Setup
                val other = side.copy(deck = trade(side.deck), prizes = side.prizes.map { swap[it] ?: it }, hand = trade(side.hand),
                    active = if (facedown) side.active?.copy(stack = listOf(side.deck.first())) else side.active)
                val changed = state.copy(
                    sides = state.sides.mapIndexed { i, it -> if (i == player) other else it },
                    asks = state.asks.map { ask -> ask.copy(options = ask.options.map { option ->
                        when (option) {
                            is Play -> option.copy(card = swap[option.card] ?: option.card)
                            is PickCard -> option.copy(card = swap[option.card] ?: option.card)
                            else -> option
                        }
                    }) })
                val aim = moment.aim?.let { it.copy(card = swap[it.card] ?: it.card) }
                val (newBoard, newPhones) = views(Moment(moment.name, changed, aim))
                assertEquals(moment.name, board, newBoard)
                assertEquals(moment.name, phones[1 - player], newPhones[1 - player])
            }
        }
    }

    private val marked = marked(DEALT)

    private class Sent(val board: String, val phones: List<String>)

    private fun sent(state: State, aimer: Int? = null, card: Int? = null): Sent {
        val match = Match(BOOK, { 0L }, { _, _ -> Rehearsal(listOf(state), marked) })
        val tokens = List(2) { match.phone("join", null).cookie!! }
        assertTrue(match.act("start"))
        if (aimer != null) assertEquals(200, match.phone("aim", tokens[aimer], "${state.asks.single().id} $card").status)
        return Sent(match.board(), tokens.map { match.phone("status", it).body })
    }

    @Test fun theJsonNamesOnlyCardsItsReaderMaySee() {
        for (moment in MOMENTS + PHONE_MOMENTS) {
            val state = moment.state ?: continue
            val sent = sent(state, moment.aim?.player, moment.aim?.card)
            assertOnlyVisibleCards(moment.name, state, sent.board, sent.phones)
        }
    }

    @Test fun onlyTheAimingPhoneLearnsWhichCardIsAimed() {
        val state = MOMENTS.first { it.name == "turn" }.state!!
        val (grass, water) = state.sides[0].hand
        val none = sent(state)
        val first = sent(state, 0, grass)
        val second = sent(state, 0, water)
        assertNotEquals(none.board, first.board)
        assertEquals(first.board, second.board)
        assertEquals(none.phones[1], first.phones[1])
        assertNotEquals(first.phones[0], second.phones[0])
    }
}
