package pokemon

import org.junit.Assert.*
import org.junit.Test

class DazedAndConfusedTest {
    private val names = listOf("Dazed and Confused", "Better Machamp")
    private val zoo = listOf(mixed("39 39 51 7 100 100 100 95 63 42", "97"), BOOK.deck("Blackout"))

    private fun board(table: Table) = boardView(emptyList(), table.game, null).table!!

    private fun foulGas(heads: Boolean): Table {
        val table = Table(9, 0, Script(heads), names) { a, b -> listOf(a.side(a.pokemon(1, "51", "99 99")), b.side(b.pokemon(2, "52"))) }
        table.choose(0, "attack:0")
        return table
    }

    @Test fun foulGasFlipsOneCoinForPoisonOrConfusion() {
        val poisoned = foulGas(true)
        assertEquals("20 with the poison after the turn", listOf(true, null, 20), poisoned.active(1).let { listOf(it.poisoned, it.condition, it.damage) })
        val confused = foulGas(false)
        assertEquals(listOf(false, Condition.Confused, 10), confused.active(1).let { listOf(it.poisoned, it.condition, it.damage) })
        assertEquals(listOf(listOf(false)), confused.state.events.filter { it.kind == Happening.Coins }.map { it.coins })
    }

    /** Porygon with a benched Hitmonchan against [defender] of Blackout. */
    private fun porygon(defender: String = "63", flips: Script = Script(), edit: InPlay.() -> InPlay = { this }) =
        Table(9, 0, flips, halves = zoo) { a, b -> listOf(
            a.side(a.pokemon(1, "39", "97 97"), a.pokemon(3, "7", "97 97 97"), hand = "95"),
            b.side(b.pokemon(2, defender, "102 102").edit(), b.pokemon(4, "52"), hand = "42"))
        }

    @Test fun conversion1ChangesTheWeaknessOfTheDefendingPokemon() {
        val table = porygon()
        table.choose(0, "attack:0")
        assertEquals(listOf(0 to Kind.Weakness), table.kinds())
        assertEquals(listOf("type:Grass", "type:Fire", "type:Water", "type:Lightning", "type:Psychic", "type:Fighting"), table.keys(0))
        assertEquals("nothing happens before the choice", null, board(table).sides[1].active!!.weakness)
        table.choose(0, "type:Fighting")
        assertEquals(Energy.Fighting, board(table).sides[1].active!!.weakness)
        assertEquals(1, table.state.player)
        assertEquals(0, table.active(1).damage)
        table.choose(1, "end")
        table.play(0, "95", 3)
        table.choose(0, "attack:0")
        assertEquals("Jab for 20, doubled", 40, table.state.events.last { it.kind == Happening.Damage }.amount)
    }

    @Test fun aChangedWeaknessLastsUntilTheBenchOrAnEvolution() {
        val benched = porygon()
        benched.choose(0, "attack:0")
        benched.choose(0, "type:Fighting")
        benched.choose(1, "retreat:4:Water")
        assertNull(benched.side(1).bench.single { it.id == 2 }.weakness)

        val evolved = porygon()
        evolved.choose(0, "attack:0")
        evolved.choose(0, "type:Fighting")
        evolved.play(1, "42", 2)
        assertNull(evolved.active(1).weakness)
    }

    @Test fun conversion1AsksNothingWithoutAWeaknessOrBehindABarrier() {
        val none = Table(9, 0, Script(), halves = listOf(zoo[0], BOOK.deck("Zap!"))) { a, b -> listOf(
            a.side(a.pokemon(1, "39", "97")), b.side(b.pokemon(2, "50")))
        }
        none.choose(0, "attack:0")
        assertEquals(1, none.state.player)
        assertNull(none.active(1).weakness)

        val barred = porygon { copy(effects = mapOf(Lasting.Barrier to 9)) }
        barred.choose(0, "attack:0")
        assertEquals(1, barred.state.player)
        assertNull(barred.active(1).weakness)
    }

    @Test fun conversion2GivesPorygonAnotherResistance() {
        val table = Table(9, 0, Script(), halves = zoo) { a, b -> listOf(
            a.side(a.pokemon(1, "39", "97 97"), a.pokemon(3, "7")), b.side(b.pokemon(2, "7", "97 97 97")))
        }
        table.choose(0, "attack:1")
        assertEquals(listOf(0 to Kind.Resistance), table.kinds())
        table.choose(0, "type:Fighting")
        assertEquals(Energy.Fighting, board(table).sides[0].active!!.resistance)
        table.choose(1, "attack:0")
        assertEquals("Jab for 20, doubled by Weakness, 30 less", 10, table.active(0).damage)
    }

    @Test fun aConfusedPorygonThatFlipsTailsChangesNothingAndItsNewWeaknessCounts() {
        val table = Table(9, 0, Script(false), halves = zoo) { a, b -> listOf(
            a.side(a.pokemon(1, "39", "97 97").copy(condition = Condition.Confused, resistance = Energy.Colorless), a.pokemon(3, "7")),
            b.side(b.pokemon(2, "63")))
        }
        table.choose(0, "attack:0")
        table.choose(0, "type:Fire")
        assertNull(table.active(1).weakness)
        assertEquals("20 to itself, 30 less against Colorless", 0, table.active(0).damage)
    }

    @Test fun boardOffersTheTypesAndBothScreensNameTheChange() {
        val table = porygon()
        table.choose(0, "attack:0")
        val ask = boardView(emptyList(), table.game, null).asks.single()
        assertEquals(listOf(2 to listOf("Grass"), 2 to listOf("Fire")), ask.options.take(2).map { it.pokemon to it.energy })
        table.choose(0, "type:Fire")
        assertEquals("Fire" to 2, table.state.events.single { it.kind == Happening.Weakness }.let { it.text to it.pokemon })
    }
}
