package pokemon

import java.util.Random
import java.util.SplittableRandom
import java.util.stream.IntStream
import org.junit.Assert.*
import org.junit.Test

private const val WARM_UP = 16

class ComputerTest {
    private class Played(val decks: List<String>, val won: Boolean, val turns: Int, val times: List<Long>, val unfinished: Boolean)

    private fun atRandom(state: State, player: Int, random: Random): List<String> {
        val ask = state.asks.first { it.player == player }
        val keys = evenly(ask.options.map { it.key }, random)
        return keys.shuffled(random).take(ask.min + random.nextInt(minOf(ask.max, keys.size) - ask.min + 1))
    }

    private fun play(seed: Int, names: List<String>, computer: Int, patience: Long = Long.MAX_VALUE): Played {
        val decks = names.map(BOOK::deck)
        // Random with seeds next to each other would deal nearly the same hands.
        val luck = SplittableRandom(seed.toLong())
        val game = Game(decks, Dice(luck.nextLong()))
        val brain = Computer(decks, computer, patience)
        val random = Random(luck.nextLong())
        val retreats = mutableSetOf<Int>()
        val times = mutableListOf<Long>()
        var answers = 0
        while (game.state.result == null && answers++ < 3000) {
            val ask = game.state.asks.first()
            val picks = if (ask.player != computer) atRandom(game.state, ask.player, random) else {
                val began = System.nanoTime()
                brain.decide(game.state).also { times += (System.nanoTime() - began) / 1_000_000 }
            }
            if (ask.player == computer && picks.firstOrNull().orEmpty().startsWith("retreat")) assertTrue("seed $seed retreats twice", retreats.add(game.state.turn))
            assertTrue("seed $seed: $ask $picks", game.answer(ask.id, ask.player, picks))
        }
        return Played(listOf(names[computer], names[1 - computer]), game.state.result?.winner == computer, game.state.turn, times, game.state.result == null)
    }

    @Test fun decidesQuickly() {
        val played = List(WARM_UP + 2 * PAIRINGS) { play(9000 + it, pairing(it.toLong()), it / PAIRINGS % 2, PATIENCE) }.drop(WARM_UP)
        val times = played.flatMap { it.times }.sorted()
        println("Slowest of ${times.size} decisions ${times.last()} ms, 99th percentile ${times[times.size * 99 / 100]} ms, one match at a time")
        assertTrue(times.last() < 1000)
    }

    @Test fun beatsRandomPlayWithEveryPairOfDecksOnEitherSide() {
        val played = IntStream.range(0, 20 * PAIRINGS).parallel().mapToObj { play(it, pairing(it.toLong()), it / PAIRINGS % 2) }.toList()
        assertTrue("a match did not end", played.none { it.unfinished })
        for ((decks, results) in played.groupBy { it.decks }.toSortedMap(compareBy { "$it" }))
            println("Computer with ${decks[0]} against ${decks[1]}: won ${results.count { it.won }} of ${results.size}")
        for ((deck, results) in played.groupBy { it.decks[0] }) {
            println("Computer with $deck: won ${results.count { it.won }} of ${results.size} against random play")
            assertTrue(deck, results.count { it.won } >= results.size * 95 / 100)
        }
        println("Average length ${played.map { it.turns }.average()} turns, slowest decision ${played.maxOf { it.times.maxOrNull() ?: 0 }} ms with all cores busy")
    }

    @Test fun endsItsTurnAlthoughEveryRetreatIsFree() {
        val names = listOf("Zap!", "Overgrowth")
        for (seed in 0L until 50) {
            val table = Table(9, 0, Dice(seed), names) { a, b -> listOf(
                a.side(a.pokemon(1, "43", damage = 20), a.pokemon(3, "50"), a.pokemon(4, "43", damage = 10)),
                b.side(b.pokemon(2, "65", "102"), b.pokemon(5, "44")))
            }
            assertTrue(table.keys(0).any { it.startsWith("retreat") })
            var answers = 0
            while (table.state.player == 0 && table.state.result == null) {
                assertTrue("seed $seed goes on", answers++ < 4)
                val ask = table.state.asks.first()
                assertTrue(table.game.answer(ask.id, ask.player, Computer(names.map(BOOK::deck), ask.player).decide(table.state)))
            }
        }
    }

    /** The same match for [viewer], with every card that this player may not see dealt again. */
    private fun redealt(state: State, viewer: Int, cards: List<CardDef>, random: Random): State {
        val setup = state.phase == Phase.Setup
        val sides = state.sides.mapIndexed { owner, side ->
            val theirs = owner != viewer
            val faceDown = if (theirs && setup) side.inPlay() else emptyList()
            val offered = state.asks.filter { it.player == viewer }.flatMap { it.options }.filterIsInstance<PickCard>().map { it.card }.toSet()
            val hidden = (side.deck + side.prizes.filterNotNull() + faceDown.flatMap { it.stack } + if (theirs) side.hand else emptyList())
                .shuffled(random).toMutableList()
            fun take(count: Int) = List(count) { hidden.removeAt(0) }
            val fresh = faceDown.associate { pokemon ->
                val basic = hidden.first { cards[it].kind == CardKind.Pokemon && cards[it].stage == 0 }
                hidden -= basic
                pokemon.id to pokemon.copy(stack = listOf(basic))
            }
            side.copy(
                // A search shows its player what the deck holds, so these cards cannot be Prizes.
                prizes = side.prizes.map { if (it == null) null else hidden.first { card -> card !in offered }.also { card -> hidden -= card } },
                hand = if (theirs) take(side.hand.size) else side.hand,
                active = side.active?.let { fresh[it.id] ?: it },
                bench = side.bench.map { fresh[it.id] ?: it },
                deck = hidden
            )
        }
        val asks = state.asks.map { ask ->
            if (ask.player == viewer || !setup) ask
            else ask.copy(options = sides[ask.player].hand.filter { cards[it].stage == 0 && cards[it].kind == CardKind.Pokemon }.map(::PickCard))
        }
        return state.copy(sides = sides, asks = asks)
    }

    @Test fun hiddenCardsAndTheNextFlipsNeverChangeADecision() {
        val asked = mutableSetOf<Kind>()
        var compared = 0
        for (seed in 0L until PAIRINGS) {
            val decks = pairing(seed).map(BOOK::deck)
            val brains = List(2) { Computer(decks, it) }
            val game = Game(decks, Dice(seed))
            val random = Random(seed)
            while (game.state.result == null) {
                val state = game.state
                val ask = state.asks[random.nextInt(state.asks.size)]
                val picks = brains[ask.player].decide(state)
                repeat(3) {
                    val other = redealt(state, ask.player, game.cards, random)
                    assertWholeDecks(other)
                    assertEquals("seed $seed, step ${state.step}, ${ask.kind}", picks, brains[ask.player].decide(other))
                    compared++
                }
                asked += ask.kind
                assertTrue(game.answer(ask.id, ask.player, picks))
            }
        }
        println("Compared $compared decisions after dealing the hidden cards again: $asked")
        assertTrue("$asked", asked.containsAll(listOf(Kind.Active, Kind.Bench, Kind.Menu, Kind.Prize, Kind.Replace, Kind.Discard, Kind.Search, Kind.Target, Kind.Strip, Kind.Find, Kind.Offer, Kind.Fetch)))
    }

    private fun decide(table: Table, player: Int) = Computer(FIRST_DECKS.map(BOOK::deck), player).decide(table.state).single()

    @Test fun takesAKnockOutThatWinsTheMatch() {
        val table = Table(9, 0, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102"), prizes = 1),
            b.side(b.pokemon(2, "46", "98", damage = 30), b.pokemon(3, "28", "98")))
        }
        assertEquals("attack:0", decide(table, 0))
    }

    @Test fun benchesABasicWhenItsOnlyPokemonIsInDanger() {
        val table = Table(9, 0, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65", damage = 30), hand = "44"),
            b.side(b.pokemon(2, "46", "98 98"), b.pokemon(3, "28", "98")))
        }
        assertEquals("play:${table.inHand(0, "44")}", decide(table, 0))
    }

    @Test fun attachesTheEnergyThatItsActiveNeedsToAttack() {
        val table = Table(9, 0, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), a.pokemon(4, "44", "99"), hand = "102"),
            b.side(b.pokemon(2, "46", damage = 40), b.pokemon(3, "28", "98")))
        }
        assertEquals("play:${table.inHand(0, "102")}:1", decide(table, 0))
    }

    @Test fun takesEnergyFromThePokemonThatNeedsIt() {
        val names = listOf("Blackout", "Zap!")
        val table = Table(9, 0, Dice(1), names) { a, b -> listOf(
            a.side(a.pokemon(1, "52", "97"), a.pokemon(4, "63", "102"), hand = "79"),
            b.side(b.pokemon(2, "58", "100 100"), b.pokemon(3, "43", "101"), b.pokemon(5, "50", "101")))
        }
        table.play(0, "79", 1)
        val brain = Computer(names.map(BOOK::deck), 0)
        assertEquals(Kind.Target, table.state.asks.single().kind)
        table.choose(0, *brain.decide(table.state).toTypedArray())
        assertEquals(listOf("energies:2:Lightning,Lightning"), brain.decide(table.state))
    }

    @Test fun neverPlaysACardThatDoesNothing() {
        val table = Table(9, 0, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102"), hand = "94"),
            b.side(b.pokemon(2, "46", "98"), b.pokemon(3, "28", "98")))
        }
        assertTrue(table.keys(0).any { it.startsWith("play:${table.inHand(0, "94")}") })
        assertFalse(decide(table, 0).startsWith("play"))
    }

    @Test fun drawsCardsOnlyWhileItsDeckLasts() {
        val names = listOf("Rain Dance", "Blackout")
        fun playsBill(deck: Int): Boolean {
            val table = Table(9, 0, Dice(1), names) { a, b -> listOf(
                a.side(a.pokemon(1, "63", "102"), a.pokemon(4, "35"), hand = "91", deck = deck), b.side(b.pokemon(2, "56"), b.pokemon(3, "65")))
            }
            return Computer(names.map(BOOK::deck), 0).decide(table.state) == listOf("play:${table.inHand(0, "91")}")
        }
        assertEquals(listOf(true, false), listOf(30, 6).map(::playsBill))
    }

    @Test fun decidesAlsoWithoutPatience() {
        val table = Table(9, 0, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102"), prizes = 1), b.side(b.pokemon(2, "46", "98", damage = 30), b.pokemon(3, "28", "98")))
        }
        assertEquals(listOf("attack:0"), Computer(FIRST_DECKS.map(BOOK::deck), 0, patience = 0).decide(table.state))
    }

    @Test fun findsTheGustOfWindThatWinsTheMatch() {
        val names = listOf("Haymaker", "Blackout")
        val table = Table(9, 0, Dice(1), names) { a, b -> listOf(
            a.side(a.pokemon(1, "7", "97"), a.pokemon(4, "20"), hand = "74 97 100", prizes = 1, discard = "88 92 93 84"),
            b.side(b.pokemon(2, "56"), b.pokemon(3, "65", damage = 30)))
        }
        val brain = Computer(names.map(BOOK::deck), 0)
        val played = mutableListOf<String>()
        while (table.state.result == null && table.state.player == 0) {
            val picks = brain.decide(table.state)
            table.choose(0, *picks.toTypedArray())
            table.state.events.lastOrNull { it.kind == Happening.Trainer }?.card?.let { if (it !in played) played += it }
        }
        assertEquals(listOf("74", "93"), played)
        assertEquals(0, table.state.result?.winner)
    }

    @Test fun scoopsUpAPokemonBeforeItsKnockOutLosesTheMatch() {
        val names = listOf("Haymaker", "Blackout")
        val table = Table(9, 0, Dice(1), names) { a, b -> listOf(
            a.side(a.pokemon(1, "20", damage = 60), a.pokemon(4, "7", "97 97"), hand = "78"),
            b.side(b.pokemon(2, "7", "97 97 97"), b.pokemon(3, "56"), prizes = 1))
        }
        assertEquals("play:${table.inHand(0, "78")}:1", Computer(names.map(BOOK::deck), 0).decide(table.state).single())
    }
}
