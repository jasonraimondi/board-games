package pokemon

import org.junit.Assert.*
import org.junit.Test

class SetupTest {
    private fun start(chance: Chance) = Game(FIRST_DECKS.map(BOOK::deck), chance)
    private fun Game.choose(player: Int, vararg numbers: String) {
        val ask = state.asks.single { it.player == player }
        val left = state.sides[player].hand.toMutableList()
        val picks = numbers.map { number -> left.first { DEALT[it].number == number }.also { left.remove(it) } }
        assertTrue(answer(ask.id, player, picks.map { "card:$it" }))
    }
    private fun Game.tap(player: Int, key: String) = answer(state.asks.single { it.player == player }.id, player, listOf(key))
    private fun Game.kinds() = state.asks.map { it.player to it.kind }
    private fun Game.decks() = state.sides.map { it.deck.size }

    private val near = "44 65 35 99 99 102 94"
    private val far = "46 28 98 98 98 24 94"
    private val nearWithout = "30 99 99 99 102 102 94"
    private val farWithout = "24 98 98 98 98 99 94"

    @Test fun bothPlaceHiddenPokemonThenTheFlipStartsTurnOne() {
        val chance = Script(false, tops = listOf(near, far))
        val game = start(chance)
        assertEquals(listOf(0 to Kind.Active, 1 to Kind.Active), game.kinds())
        assertEquals(listOf("44", "65", "35"), numbers(game.state.asks[0].options.map { (it as PickCard).card }))
        assertEquals(listOf(53, 53), game.decks())

        game.choose(1, "28")
        assertEquals(listOf(0 to Kind.Active, 1 to Kind.Bench), game.kinds())
        assertEquals(listOf(0, 5), game.state.asks[1].let { listOf(it.min, it.max) })
        game.choose(1)
        assertEquals(listOf(0 to Kind.Active), game.kinds())
        game.choose(0, "65")
        assertEquals(emptyList<Event>(), game.state.events)
        assertEquals(Phase.Setup, game.state.phase)
        game.choose(0, "35", "44")

        val state = game.state
        assertEquals(listOf(47, 46), game.decks())
        assertEquals(listOf(6, 6), state.sides.map { it.prizes.filterNotNull().size })
        assertEquals(listOf(4, 7), state.sides.map { it.hand.size })
        assertEquals(listOf("35", "44"), numbers(state.sides[0].bench.map { it.stack.single() }))
        assertEquals(listOf(1, 1), listOf(state.turn, state.player))
        assertEquals(listOf(1 to Kind.Menu), game.kinds())
        assertEquals(listOf(Happening.First to 1, Happening.Turn to 1, Happening.Draw to 1), state.events.map { it.kind to it.player })
        chance.assertUsedUp()
        assertWholeDecks(state)
    }

    @Test fun headsLetsPlayerZeroGoFirst() {
        val game = start(Script(true, tops = listOf(near, far)))
        game.choose(0, "44")
        game.choose(0)
        game.choose(1, "46")
        game.choose(1)
        assertEquals(0, game.state.player)
        assertEquals(listOf(46, 47), game.decks())
    }

    @Test fun oneMulliganShowsTheHandAndGivesUpToTwoCards() {
        val chance = Script(false, tops = listOf(near, farWithout, far))
        val game = start(chance)
        assertEquals(listOf(0 to Kind.Mulligan), game.kinds())
        assertEquals(farWithout.split(" "), numbers(game.state.asks.single().shown))
        assertTrue(game.tap(0, "seen"))
        assertEquals(listOf(0 to Kind.Bonus), game.kinds())
        assertEquals(listOf("number:0", "number:1", "number:2"), game.state.asks.single().options.map { it.key })
        assertEquals(emptyList<Int>(), game.state.asks.single().shown)
        assertEquals(far.split(" "), numbers(game.state.sides[1].hand))
        assertTrue(game.tap(0, "number:2"))
        assertEquals(9, game.state.sides[0].hand.size)
        game.choose(0, "44")
        game.choose(0)
        game.choose(1, "46")
        game.choose(1)
        assertEquals(listOf(45, 46), game.decks())
        assertEquals(listOf(Happening.Mulligan to 1, Happening.Draw to 0), game.state.events.take(2).map { it.kind to it.player })
        chance.assertUsedUp()
    }

    @Test fun everyMulliganOffersTheBonusAgain() {
        val game = start(Script(tops = listOf(near, farWithout, farWithout, far)))
        for (bonus in listOf("number:1", "number:0")) {
            assertEquals(listOf(0 to Kind.Mulligan), game.kinds())
            game.tap(0, "seen")
            game.tap(0, bonus)
        }
        assertEquals(listOf(0 to Kind.Active, 1 to Kind.Active), game.kinds())
        assertEquals(listOf(52, 53), game.decks())
    }

    @Test fun twoHandsWithoutBasicsAreRedrawnWithNoAsk() {
        val chance = Script(tops = listOf(nearWithout, farWithout, near, far))
        val game = start(chance)
        assertEquals(listOf(0 to Kind.Active, 1 to Kind.Active), game.kinds())
        assertEquals(listOf(53, 53), game.decks())
        assertEquals(listOf(Happening.Mulligan to 0, Happening.Mulligan to 1), game.state.events.map { it.kind to it.player })
        chance.assertUsedUp()
    }

    @Test fun nobodyElseLearnsWhetherAPlayerHasAnotherBasic() {
        fun seenByOthers(hand: String): List<Any> {
            val game = start(Script(true, tops = listOf(near, hand)))
            val seen = mutableListOf<Any>()
            fun look() { seen.addAll(listOf(boardView(emptyList(), game, null), phoneView(0, emptyList(), game, null))) }
            game.choose(1, "46")
            look()
            game.choose(0, "44")
            look()
            game.choose(0)
            look()
            assertEquals(listOf(1 to Kind.Bench), game.kinds())
            game.choose(1)
            look()
            assertEquals(listOf(0 to Kind.Menu), game.kinds())
            return seen
        }
        assertEquals(seenByOthers("46 28 98 98 98 24 94"), seenByOthers("46 98 98 98 98 24 94"))
    }

    @Test fun atMostFiveGoOnTheOpeningBench() {
        val game = start(Script(true, tops = listOf("44 44 44 44 65 65 65", far)))
        game.choose(0, "44")
        val ask = game.state.asks.single { it.player == 0 }
        assertEquals(6, ask.options.size)
        val before = game.state
        assertFalse(game.answer(ask.id, 0, ask.options.map { it.key }))
        assertEquals(before, game.state)
        assertTrue(game.answer(ask.id, 0, ask.options.take(5).map { it.key }))
        assertEquals(5, game.state.sides[0].bench.size)
    }
}
