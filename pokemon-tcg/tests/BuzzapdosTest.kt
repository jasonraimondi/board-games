package pokemon

import org.junit.Assert.*
import org.junit.Test

class BuzzapdosTest {
    private val names = listOf("Buzzapdos", "Haymaker")

    /** Zapdos in front of an Electrode that carries one Lightning Energy, and Doduo. */
    private fun buzzing(energy: String = "100 100", hand: String = "", prizes: Int = 6, chance: Chance = Script(true), edit: InPlay.() -> InPlay = { this }) =
        Table(9, 0, chance, names) { a, b -> listOf(
            a.side(a.pokemon(1, "16", energy), a.pokemon(3, "67 21", "100").edit(), a.pokemon(4, "48"), hand = hand),
            b.side(b.pokemon(2, "7", "97"), hand = "92", prizes = prizes))
        }

    private fun Table.buzz(target: Int, type: String) {
        choose(0, "buzzap:3:$target")
        choose(0, "type:$type")
    }

    private fun board(table: Table) = boardView(emptyList(), table.game, null).table!!

    @Test fun electrodeIsKnockedOutAndGivesTwoEnergyOfTheChosenType() {
        val table = buzzing()
        assertEquals(listOf("buzzap:3:1", "buzzap:3:4"), table.keys(0).filter { it.startsWith("buzzap") })
        table.choose(0, "buzzap:3:1")
        assertEquals(listOf(0 to Kind.Buzzap), table.kinds())
        assertEquals(listOf("type:Grass", "type:Fire", "type:Water", "type:Lightning", "type:Psychic", "type:Fighting"), table.keys(0))
        table.choose(0, "type:Water")
        assertEquals("the opponent takes a Prize", listOf(1 to Kind.Prize), table.kinds())
        assertEquals(mapOf("Lightning" to 2, "Water2" to 1), board(table).sides[0].active!!.energy)
        assertEquals("Voltorb and its Energy", setOf("67", "100"), table.numbers(table.side(0).discard).takeLast(2).toSet())
        assertEquals(listOf(4), table.side(0).bench.map { it.id })
        table.choose(1, "prize:0")
        assertEquals(5, table.side(1).prizes.count { it != null })
        assertEquals("the same turn goes on", listOf(listOf(0 to Kind.Menu), 9), listOf(table.kinds(), table.state.turn))
        assertWholeDecks(table.state)
    }

    @Test fun theTwoEnergyPayAnAttackAndTheOneEnergyCardOfTheTurnIsLeft() {
        val table = buzzing(hand = "100")
        assertFalse("attack:0" in table.keys(0))
        table.buzz(1, "Lightning")
        table.choose(1, "prize:0")
        assertTrue(table.plays(0, "100").isNotEmpty())
        assertTrue("four Lightning for Thunderbolt", "attack:1" in table.keys(0))
        table.choose(0, "attack:1")
        assertEquals(emptyList<Int>(), table.active(0).energy)
        assertEquals("Electrode is a card in the discard pile", "21", table.numbers(table.side(0).discard).first { it == "21" })
    }

    @Test fun anotherTypeDoesNotPayForLightning() {
        val table = buzzing()
        table.buzz(1, "Water")
        table.choose(1, "prize:0")
        assertFalse(table.keys(0).any { it.startsWith("attack") })
    }

    @Test fun energyRemovalTakesTheElectrodeAsOneCard() {
        val table = buzzing()
        table.buzz(1, "Lightning")
        table.choose(1, "prize:0")
        table.choose(0, "end")
        table.play(1, "92", 1)
        val ask = table.state.asks.single()
        assertEquals(Kind.Energy, ask.kind)
        table.choose(1, ask.options.map { it.key }.first { "Lightning2" in it })
        assertEquals(mapOf("Lightning" to 2), board(table).sides[0].active!!.energy)
        assertTrue("21" in table.numbers(table.side(0).discard))
    }

    @Test fun anActiveElectrodeIsReplacedBeforeTheTurnGoesOn() {
        val table = Table(9, 0, Script(), names) { a, b -> listOf(
            a.side(a.pokemon(3, "67 21"), a.pokemon(1, "16"), a.pokemon(4, "48")), b.side(b.pokemon(2, "7")))
        }
        table.buzz(1, "Lightning")
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), table.kinds().toSet())
    }

    @Test fun needsAnotherPokemonAndAPowerThatIsOn() {
        val alone = Table(9, 0, Script(), names) { a, b -> listOf(a.side(a.pokemon(3, "67 21")), b.side(b.pokemon(2, "7"))) }
        assertFalse(alone.keys(0).any { it.startsWith("buzzap") })
        for (condition in Condition.values()) assertFalse("$condition", buzzing { copy(condition = condition) }.keys(0).any { it.startsWith("buzzap") })
    }

    @Test fun givingTheLastPrizeLosesAndBothScreensAreWarned() {
        val table = buzzing(prizes = 1)
        assertEquals(listOf(true, true), boardView(emptyList(), table.game, null).asks.single().options.filter { it.power == "Buzzap" }.map { it.loses })
        assertEquals(listOf(false, false), boardView(emptyList(), buzzing().game, null).asks.single().options.filter { it.power == "Buzzap" }.map { it.loses })
        table.buzz(1, "Fire")
        assertNotNull(table.state.result)
    }

    @Test fun thunderAndElectricShockHurtTheirUserOnTails() {
        fun hit(stack: String, energy: String, heads: Boolean) = Table(9, 0, Script(heads), listOf("Buzzapdos", "Haymaker")) { a, b -> listOf(
            a.side(a.pokemon(1, stack, energy)), b.side(b.pokemon(2, "7"))) }.also { it.choose(0, "attack:0") }
        assertEquals(listOf(30, 0), listOf(false, true).map { hit("16", "100 100 100 100", it).active(0).damage })
        assertEquals(listOf(10, 0), listOf(false, true).map { hit("67 21", "100 100 100", it).active(0).damage })
    }

    @Test fun fullHealCuresTheActivePokemonOfEverything() {
        val table = Table(9, 0, Script(), names) { a, b -> listOf(
            a.side(a.pokemon(1, "16").copy(condition = Condition.Asleep, poisoned = true), hand = "82"), b.side(b.pokemon(2, "7"))) }
        table.play(0, "82")
        assertEquals(listOf(null, false), table.active(0).let { listOf(it.condition, it.poisoned) })
        assertEquals(listOf("Asleep", "Poisoned"), table.state.events.filter { it.kind == Happening.Cure }.map { it.text })
    }
}
