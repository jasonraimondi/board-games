package pokemon

import java.util.Random
import org.junit.Assert.*
import org.junit.Test

class RandomMatchTest {
    private val attacked = mutableSetOf<Pair<String, String>>()
    private val told = mutableSetOf<Pair<Happening, String>>()
    private val trainersPlayed = mutableSetOf<String>()
    private val questions = mutableSetOf<Kind>()

    private fun check(state: State) {
        assertWholeDecks(state)
        if (state.result != null) {
            assertEquals(emptyList<Ask>(), state.asks)
            assertEquals(Phase.Over, state.phase)
            return
        }
        assertTrue("nobody can move", state.asks.isNotEmpty())
        assertEquals(state.asks.size, state.asks.map { it.player }.distinct().size)
        for (ask in state.asks) {
            assertTrue("${ask.kind}", ask.options.isNotEmpty() && ask.options.size >= ask.min)
            assertEquals(ask.options.size, ask.options.map { it.key }.distinct().size)
        }
        if (state.asks.any { it.kind == Kind.Menu }) assertEquals(1, state.asks.size)
    }

    private fun finish(game: Game, random: Random, eager: Boolean): Result {
        check(game.state)
        repeat(5000) {
            val state = game.state
            state.result?.let { return it }
            val ask = state.asks[random.nextInt(state.asks.size)]
            val keys = ask.options.map { it.key }
            val attacks = keys.filter { it.startsWith("attack") }
            val most = minOf(ask.max, keys.size)
            val picks = when {
                eager && attacks.isNotEmpty() -> listOf(attacks[random.nextInt(attacks.size)])
                eager && ask.kind == Kind.Menu && keys.size > 1 -> listOf(keys[random.nextInt(keys.size - 1)])
                else -> keys.shuffled(random).take(ask.min + random.nextInt(most - ask.min + 1))
            }
            picks.singleOrNull()?.takeIf { it.startsWith("attack:") }?.let { key ->
                val card = game.cards[state.sides[ask.player].active!!.stack.last()]
                attacked += card.number to card.attacks[key.removePrefix("attack:").toInt()].name
            }
            questions += ask.kind
            ask.options.filterIsInstance<Play>().filter { it.key in picks }.map { game.cards[it.card] }
                .filter { it.kind == CardKind.Trainer }.mapTo(trainersPlayed) { it.name }
            assertTrue(game.answer(ask.id, ask.player, picks))
            told += game.state.events.filter { it.n >= state.nextEvent }.map { it.kind to it.text }
            assertEquals(state.step + 1, game.state.step)
            check(game.state)
        }
        throw AssertionError("no result after 5000 answers")
    }

    @Test fun randomMatchesKeepEveryCardAndEnd() {
        val results = (0 until 4000L).map { seed ->
            val decks = if (seed % 4 < 2) DECKS else DECKS.reversed()
            try {
                val game = Game(decks.map(BOOK::deck), Dice(seed))
                finish(game, Random(seed + 1_000_000), eager = seed % 2 == 0L)
            } catch (e: Throwable) {
                throw AssertionError("seed $seed", e)
            }
        }
        println("Random matches: ${results.groupingBy { it }.eachCount()}")
        assertEquals(setOf(0, 1), results.map { it.winner }.toSet())
        assertEquals(Reason.values().toSet(), results.flatMap { it.reasons }.toSet())
        assertEquals(BOOK.cards.values.flatMap { card -> card.attacks.map { card.number to it.name } }.toSet(), attacked)
        for (seen in listOf(Happening.Inflict to "Poisoned", Happening.Inflict to "Confused", Happening.Inflict to "Paralyzed",
            Happening.Cure to "Paralyzed", Happening.Coins to "Confused", Happening.Damage to "self",
            Happening.Damage to "poison", Happening.Heal to "", Happening.Shield to "", Happening.SuddenDeath to ""))
            assertTrue("$seen", seen in told)
        assertEquals(BOOK.cards.values.filter { it.kind == CardKind.Trainer }.map { it.name }.toSet(), trainersPlayed)
        assertTrue("$questions", questions.containsAll(listOf(Kind.Energy, Kind.Trade, Kind.Retrieve, Kind.Lass)))
    }

    @Test fun randomSuddenDeathMatchesEnd() {
        for (seed in 0 until 500L) {
            val table = Table(9, 0, Dice(seed)) { a, b -> listOf(
                a.side(a.pokemon(1, "65", damage = 30).copy(poisoned = true)),
                b.side(b.pokemon(2, "46", damage = 40).copy(poisoned = true)))
            }
            table.choose(0, "end")
            assertEquals("seed $seed", Phase.Setup, table.state.phase)
            finish(table.game, Random(seed), eager = true)
        }
    }
}
