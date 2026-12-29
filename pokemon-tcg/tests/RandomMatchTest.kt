package pokemon

import java.util.Random
import kotlin.random.asKotlinRandom
import kotlinx.serialization.encodeToString
import org.junit.Assert.*
import org.junit.Test

class RandomMatchTest {
    private val attacked = mutableSetOf<Pair<String, String>>()
    private val told = mutableSetOf<Pair<Happening, String>>()
    private val trainersPlayed = mutableSetOf<String>()
    private val questions = mutableSetOf<Kind>()

    private fun checkViews(state: State, marked: List<CardDef>) {
        val engine = Rehearsal(listOf(state), marked)
        assertOnlyVisibleCards("step ${state.step}", state, json.encodeToString(boardView(emptyList(), engine, null)),
            List(2) { json.encodeToString(phoneView(it, emptyList(), engine, null)) })
    }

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
            assertTrue("${ask.kind}", (ask.options.isNotEmpty() || ask.kind == Kind.Bench) && ask.options.size >= ask.min)
            assertEquals(ask.options.size, ask.options.map { it.key }.distinct().size)
        }
        if (state.asks.any { it.kind == Kind.Menu }) assertEquals(1, state.asks.size)
    }

    private fun finish(game: Game, random: Random, eager: Boolean, views: Boolean = false): Result {
        val marked = marked(game.cards)
        check(game.state)
        repeat(5000) {
            val state = game.state
            if (views) checkViews(state, marked)
            state.result?.let { return it }
            val ask = state.asks[random.nextInt(state.asks.size)]
            val keys = evenly(ask.options.map { it.key }, random)
            val attacks = keys.filter { it.startsWith("attack") }
            val most = minOf(ask.max, keys.size)
            val picks = when {
                eager && attacks.isNotEmpty() -> listOf(attacks[random.nextInt(attacks.size)])
                // Two Pokémon with free Retreat could change places forever.
                eager && ask.kind == Kind.Menu -> listOf(keys.filter { it.startsWith("play") }.ifEmpty { keys }.random(random.asKotlinRandom()))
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
        val results = (0 until 9800L).map { seed ->
            try {
                val game = Game(pairing(seed).map(BOOK::deck), Dice(seed))
                finish(game, Random(seed + 1_000_000), eager = seed / PAIRINGS % 2 == 0L, views = seed < 12 * PAIRINGS)
            } catch (e: Throwable) {
                throw AssertionError("seed $seed, ${pairing(seed)}", e)
            }
        }
        println("Random matches: ${results.groupingBy { it }.eachCount()}")
        assertEquals(setOf(0, 1), results.map { it.winner }.toSet())
        assertEquals(Reason.values().toSet(), results.flatMap { it.reasons }.toSet())
        // No offered deck holds both Alakazam and the Psychic Energy for its attack.
        assertEquals(BOOK.cards.values.flatMap { card -> card.attacks.map { card.number to it.name } }.toSet() - ("1" to "Confuse Ray"), attacked)
        for (seen in listOf(Happening.Inflict to "Poisoned", Happening.Inflict to "Confused", Happening.Inflict to "Paralyzed",
            Happening.Cure to "Paralyzed", Happening.Coins to "Confused", Happening.Damage to "self",
            Happening.Damage to "poison", Happening.Heal to "", Happening.Shield to "", Happening.Inflict to "Asleep", Happening.Cure to "Asleep", Happening.Coins to "Asleep",
            Happening.Coins to "Sand-attack", Happening.Lasting to "Barrier", Happening.Lasting to "Harden", Happening.Lasting to "Sand-attack",
            Happening.Lasting to "Destiny Bond", Happening.Bond to "", Happening.Toss to "", Happening.Search to "", Happening.ScoopUp to "",
            Happening.Trade to "", Happening.Attach to "Rain Dance", Happening.Damage to "Strikes Back", Happening.Weakness to "Fire", Happening.Resistance to "Water", Happening.Swap to "", Happening.Return to "", Happening.Buzzap to "Water2", Happening.Cure to "Poisoned"))
            assertTrue("$seen", seen in told)
        assertEquals(BOOK.cards.values.filter { it.kind == CardKind.Trainer }.map { it.name }.toSet(), trainersPlayed)
        assertTrue("$questions", questions.containsAll(listOf(Kind.Energy, Kind.Trade, Kind.Retrieve, Kind.Lass, Kind.Discard, Kind.Search, Kind.Target, Kind.Strip, Kind.Find, Kind.Offer, Kind.Fetch, Kind.Weakness, Kind.Resistance, Kind.Return, Kind.Buzzap)))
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
