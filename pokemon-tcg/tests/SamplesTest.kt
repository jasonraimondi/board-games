package pokemon

import java.io.File
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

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
            val inPlay = (side.bench + listOfNotNull(side.active)).flatMap { it.stack + it.energy + it.plusPower }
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
}
