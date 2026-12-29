package pokemon

import org.junit.Assert.*
import org.junit.Test

class RainDanceTest {
    private val names = listOf("Rain Dance", "Haymaker")
    private val afloat = listOf(mixed("63 63 42 2 2 7 7 78 97 97 96 102 102 102 102 102 102 102 102 76", "102"), BOOK.deck("Haymaker"))

    private fun board(table: Table) = boardView(emptyList(), table.game, null)
    private fun phone(table: Table, player: Int) = phoneView(player, emptyList(), table.game, null)
    private fun waters(count: Int) = List(count) { "102" }.joinToString(" ")

    private fun dancing(hand: String, condition: Condition? = null, poisoned: Boolean = false) = Table(9, 0, halves = afloat) { a, b -> listOf(
        a.side(a.pokemon(1, "63 42 2").copy(condition = condition, poisoned = poisoned), a.pokemon(3, "63"), a.pokemon(4, "7"), hand = hand),
        b.side(b.pokemon(2, "7")))
    }

    @Test fun rainDanceAttachesAnyNumberOfWaterEnergyBesidesTheOneOfTheTurn() {
        val table = dancing(waters(5) + " 97")
        repeat(3) { table.play(0, "102", 3) }
        assertEquals(listOf("102", "102", "102"), table.numbers(table.side(0).bench.first { it.id == 3 }.energy))
        assertFalse(board(table).table!!.sides[0].energyUsed)
        assertEquals(listOf("Rain Dance", "Rain Dance", "Rain Dance"), table.state.events.filter { it.kind == Happening.Attach }.map { it.text })
        table.play(0, "97", 4)
        assertTrue(board(table).table!!.sides[0].energyUsed)
        assertEquals("", table.state.events.last { it.kind == Happening.Attach }.text)
        table.play(0, "102", 1)
        assertEquals(listOf("1", "3"), table.plays(0, "102"))
    }

    @Test fun waterOnAnotherTypeOfPokemonIsTheEnergyOfTheTurn() {
        val table = dancing(waters(3) + " 97")
        assertEquals(listOf("1", "3", "4"), table.plays(0, "102"))
        assertEquals(mapOf(1 to "Rain Dance", 3 to "Rain Dance", 4 to null),
            phone(table, 0).ask!!.options.filter { it.card == "102" }.associate { it.pokemon to it.power })
        table.play(0, "102", 4)
        assertEquals(listOf("1", "3"), table.plays(0, "102"))
        assertEquals(emptyList<String>(), table.plays(0, "97"))
    }

    @Test fun rainDanceStopsWhileBlastoiseIsAsleepConfusedOrParalyzedButNotPoisoned() {
        for (condition in Condition.values()) {
            val table = dancing(waters(2), condition)
            table.play(0, "102", 3)
            assertEquals("$condition", emptyList<String>(), table.plays(0, "102"))
            assertTrue(board(table).table!!.sides[0].energyUsed)
            assertEquals("Rain Dance" to false, board(table).table!!.sides[0].active!!.let { it.power to it.powerWorks })
        }
        val poisoned = dancing(waters(2), poisoned = true)
        poisoned.play(0, "102", 3)
        assertEquals(listOf("1", "3", "4"), poisoned.plays(0, "102"))
        assertEquals("Rain Dance" to true, board(poisoned).table!!.sides[0].active!!.let { it.power to it.powerWorks })
    }

    @Test fun aSecondBlastoiseOnTheBenchKeepsTheRainFalling() {
        val table = Table(9, 0, halves = afloat) { a, b -> listOf(
            a.side(a.pokemon(1, "63 42 2").copy(condition = Condition.Asleep), a.pokemon(3, "63 2"), hand = waters(3)),
            b.side(b.pokemon(2, "7")))
        }
        repeat(2) { table.play(0, "102", 1) }
        assertFalse(board(table).table!!.sides[0].energyUsed)
    }

    @Test fun theOtherSidesBlastoiseDoesNotHelp() {
        val table = Table(9, 0, halves = listOf(afloat[0], BOOK.deck("Rain Dance"))) { a, b -> listOf(
            a.side(a.pokemon(1, "63"), hand = waters(2)), b.side(b.pokemon(2, "63 42 2")))
        }
        table.play(0, "102", 1)
        assertEquals(emptyList<String>(), table.plays(0, "102"))
    }

    @Test fun hydroPumpAddsTenForEachSpareWaterUpToTwo() {
        fun damage(energy: String): Int {
            val table = Table(9, 0, halves = afloat) { a, b -> listOf(a.side(a.pokemon(1, "63 42 2", energy)), b.side(b.pokemon(2, "7"))) }
            table.choose(0, "attack:0")
            return table.active(1).damage
        }
        assertEquals(listOf(40, 50, 60, 60), listOf(3, 4, 5, 6).map { damage(waters(it)) })
        assertEquals("only Water counts", 40, damage("102 102 102 96 97"))
    }

    private fun breeding(turn: Int = 9, entered: Int = 0, stack: String = "63", hand: String = "76 2") = Table(turn, 0, decks = names) { a, b -> listOf(
        a.side(a.pokemon(1, "35"), a.pokemon(3, stack, "102", damage = 20).copy(enteredTurn = entered, poisoned = true), hand = hand),
        b.side(b.pokemon(2, "7")))
    }

    @Test fun breederPutsBlastoiseStraightOnSquirtleAndItsPowerWorksAtOnce() {
        val table = breeding(hand = "76 2 " + waters(3))
        assertEquals(listOf("3"), table.plays(0, "76"))
        table.play(0, "76", 3)
        val bred = board(table).table!!.sides[0].bench.single()
        assertEquals(PokemonView(3, "2", hp = 100, left = 80, damage = 20, energy = mapOf("Water" to 1), under = listOf("63"), power = "Rain Dance", powerWorks = true), bred)
        assertEquals("76", table.numbers(table.side(0).discard).last())
        assertEquals("2", table.state.events.single { it.kind == Happening.Evolve }.card)
        repeat(3) { table.play(0, "102", 3) }
        assertFalse(board(table).table!!.sides[0].energyUsed)
        assertWholeDecks(table.state)
    }

    @Test fun breederNeedsATurnInWhichThatPokemonMayEvolve() {
        assertEquals(emptyList<String>(), breeding(turn = 1).plays(0, "76"))
        assertEquals(emptyList<String>(), breeding(entered = 9).plays(0, "76"))
        assertEquals("only a Basic", emptyList<String>(), breeding(stack = "63 42").plays(0, "76"))
        assertEquals("only the matching Basic", emptyList<String>(), breeding(stack = "35").plays(0, "76"))
        assertEquals("no Stage 2 in hand", emptyList<String>(), breeding(hand = "76 42 6").plays(0, "76"))
    }

    @Test fun scoopUpOnABredBlastoiseReturnsSquirtle() {
        val table = Table(9, 0, halves = afloat) { a, b -> listOf(
            a.side(a.pokemon(1, "7"), a.pokemon(3, "63 2"), hand = "78", discard = ""), b.side(b.pokemon(2, "7")))
        }
        table.play(0, "78", 3)
        assertEquals(listOf("63"), table.numbers(table.side(0).hand))
        assertEquals(listOf("78", "2"), table.numbers(table.side(0).discard))
    }

    @Test fun traderSwapsAPokemonInTheHandForOneInTheDeckAndShowsBoth() {
        val table = Table(9, 0, Dice(1), names) { a, b -> listOf(a.side(a.pokemon(1, "63"), hand = "77 35 6 102 88", deck = 45), b.side(b.pokemon(2, "7"))) }
        val deck = table.side(0).deck.size
        table.play(0, "77")
        assertEquals(listOf(0 to Kind.Offer), table.kinds())
        assertEquals(listOf("35", "6"), phone(table, 0).ask!!.options.map { it.card })
        assertEquals(emptyList<OptionView>(), board(table).asks.single().options)
        table.choose(0, "card:${table.inHand(0, "35")}")
        assertEquals(listOf(0 to Kind.Fetch), table.kinds())
        val offered = phone(table, 0).ask!!
        assertEquals(listOf("35"), offered.shown)
        assertEquals(setOf("2", "6", "35", "42", "63"), offered.options.map { it.card }.toSet())
        assertEquals(emptyList<String>(), board(table).asks.single().shown)
        assertEquals(emptyList<OptionView>(), board(table).asks.single().options)
        assertNull(phone(table, 1).ask)
        table.choose(0, offered.options.first { it.card == "2" }.key)
        assertEquals(listOf("6", "102", "88", "2"), table.numbers(table.side(0).hand))
        assertEquals(deck, table.side(0).deck.size)
        assertTrue("35" in table.numbers(table.side(0).deck))
        assertEquals(listOf("35", "2"), table.state.events.single { it.kind == Happening.Trade }.cards)
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun traderNeedsAPokemonInTheHandAndKeepsItIfTheDeckHasNone() {
        fun trading(hand: String) = Table(9, 0, Dice(1), halves = listOf(mixed("63 35 77 88", "102"), BOOK.deck("Haymaker"))) { a, b ->
            listOf(a.side(a.pokemon(1, "63"), hand = hand), b.side(b.pokemon(2, "7")))
        }
        assertEquals(emptyList<String>(), trading("77 88 102").plays(0, "77"))
        val table = trading("77 35")
        table.play(0, "77")
        table.choose(0, "card:${table.inHand(0, "35")}")
        assertEquals(listOf("seen"), table.keys(0))
        table.choose(0, "seen")
        assertEquals(listOf("35"), table.numbers(table.side(0).hand))
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
    }

    private fun played(table: Table, decks: List<List<CardDef>>): List<String> {
        val brain = Computer(decks, 0)
        val done = mutableListOf<String>()
        while (table.state.result == null && table.state.player == 0) {
            assertTrue("$done goes on", done.size < 20)
            val picks = brain.decide(table.state)
            val key = picks.single().split(":")
            done += if (key[0] in listOf("play", "card")) table.numbers(listOf(key[1].toInt())).single() else key[0]
            table.choose(0, *picks.toTypedArray())
        }
        return done
    }

    @Test fun theComputerDancesUntilHydroPumpAndAttacks() {
        val table = dancing(waters(4))
        val done = played(table, afloat)
        assertEquals("attack", done.last())
        assertTrue("$done", done.count { it == "102" } >= 3)
        assertTrue(table.active(1).damage >= 40)
    }

    @Test fun theComputerTradesForBlastoiseAndBreedsIt() {
        val table = Table(9, 0, Dice(1), names) { a, b -> listOf(
            a.side(a.pokemon(1, "35"), a.pokemon(3, "63", "102"), hand = "76 77 35 " + waters(3)), b.side(b.pokemon(2, "7", "97 97")))
        }
        val done = played(table, names.map(BOOK::deck))
        assertEquals("$done", listOf("77", "35", "2", "76"), done.filter { it in listOf("77", "35", "2", "76") })
        assertTrue("$done", done.count { it == "102" } >= 2)
    }

    @Test fun theComputerRemembersItsRetreatAfterManyOtherEvents() {
        val zap = listOf("Zap!", "Overgrowth")
        val table = Table(9, 0, decks = zap) { a, b -> listOf(
            a.side(a.pokemon(1, "43", damage = 20), a.pokemon(3, "50"), a.pokemon(4, "43", damage = 10)), b.side(b.pokemon(2, "65", "102"), b.pokemon(5, "44")))
        }
        table.choose(0, "retreat:3")
        assertTrue(table.keys(0).any { it.startsWith("retreat") })
        val decks = zap.map(BOOK::deck)
        assertEquals("end", Computer(decks, 0).decide(table.state.copy(events = emptyList())).single())
    }
}
