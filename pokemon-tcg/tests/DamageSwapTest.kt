package pokemon

import java.util.Random
import org.junit.Assert.*
import org.junit.Test

class DamageSwapTest {
    private val names = listOf("Damage Swap", "Haymaker")
    private val alakazam = "43 32 1"

    /** Machamp with [damage] in front of Alakazam and Chansey. */
    private fun swapping(damage: Int = 80, chansey: Int = 0, hand: String = "", chance: Chance = Script(), edit: InPlay.() -> InPlay = { this }) =
        Table(9, 0, chance, names) { a, b -> listOf(
            a.side(a.pokemon(1, "52 34 8", "97 97 97 96", damage), a.pokemon(3, alakazam).edit(), a.pokemon(4, "3", "96", chansey), hand = hand),
            b.side(b.pokemon(2, "7", "97 97 97")))
        }

    private fun swaps(table: Table) = table.keys(0).filter { it.startsWith("swap") }
    private fun damages(table: Table) = table.side(0).inPlay().associate { it.id to it.damage }

    @Test fun movesOneCounterOrAllThatFitAsOftenAsOneLikes() {
        val table = swapping()
        assertEquals(listOf("swap:1:3:10", "swap:1:3:70", "swap:1:4:10", "swap:1:4:80"), swaps(table))
        table.choose(0, "swap:1:4:10")
        table.choose(0, "swap:1:3:70")
        table.choose(0, "swap:3:4:70")
        assertEquals(mapOf(1 to 0, 3 to 0, 4 to 80), damages(table))
        table.choose(0, "swap:4:1:10")
        table.choose(0, "swap:1:4:10")
        assertEquals("back again, because the card has no limit", mapOf(1 to 0, 3 to 0, 4 to 80), damages(table))
        assertEquals(9, table.state.turn)
        table.choose(0, "attack:0")
        assertEquals(60, table.active(1).damage)
    }

    @Test fun neverKnocksOutThePokemonThatTakesTheDamage() {
        val table = swapping(damage = 90, chansey = 100)
        assertEquals("Chansey has 20 left, Alakazam 80 and Machamp 10",
            setOf("swap:1:3:10", "swap:1:3:70", "swap:1:4:10", "swap:4:3:10", "swap:4:3:70"), swaps(table).toSet())
    }

    @Test fun worksOnlyWhileAnAlakazamIsNotAsleepConfusedOrParalyzed() {
        for (condition in Condition.values()) assertEquals("$condition", emptyList<String>(), swaps(swapping { copy(condition = condition) }))
        assertEquals(4, swaps(swapping { copy(poisoned = true) }).size)
        assertEquals(emptyList<String>(), swaps(swapping(damage = 0)))
    }

    @Test fun defendersAndWeaknessDoNotCountAndTheEventNamesBothPokemon() {
        val table = swapping { copy(defenders = listOf(stack.first())) }
        table.choose(0, "swap:1:3:10")
        assertEquals(10, table.side(0).bench.first { it.id == 3 }.damage)
        assertEquals(listOf(1, 3, 10), table.state.events.single { it.kind == Happening.Swap }.let { listOf(it.pokemon, it.onto, it.amount) })
    }

    @Test fun boardOffersTheSwapsToo() {
        val options = boardView(emptyList(), swapping().game, null).asks.single().options.filter { it.power == "Damage Swap" }
        assertEquals(listOf(Triple(1, 3, 10), Triple(1, 3, 70), Triple(1, 4, 10), Triple(1, 4, 80)), options.map { Triple(it.giver, it.pokemon, it.number) })
    }

    @Test fun pokemonCenterHealsAllAndTakesEnergyOnlyFromThoseItHealed() {
        val table = swapping(damage = 0, chansey = 80, hand = "85")
        table.play(0, "85")
        assertEquals(mapOf(1 to 0, 3 to 0, 4 to 0), damages(table))
        assertEquals(listOf(4, 0), listOf(table.active(0).energy.size, table.side(0).bench.first { it.id == 4 }.energy.size))
        assertEquals(listOf("85", "96"), table.numbers(table.side(0).discard).takeLast(2))
        assertFalse((table.state.asks.single().options + swapping(damage = 0, hand = "85").state.asks.single().options)
            .filterIsInstance<Play>().any { it.effect })
    }

    @Test fun maintenancePutsTwoCardsBackAndDrawsOne() {
        val table = swapping(hand = "83 97 97 88", chance = Dice(1))
        val deck = table.side(0).deck.size
        table.play(0, "83")
        assertEquals(listOf(0 to Kind.Return), table.kinds())
        assertEquals("Board shows no card", emptyList<OptionView>(), boardView(emptyList(), table.game, null).asks.single().options)
        val energy = table.side(0).hand.filter { table.numbers(listOf(it)) == listOf("97") }
        table.choose(0, *energy.map { "card:$it" }.toTypedArray())
        assertEquals(listOf(2, deck + 1), listOf(table.side(0).hand.size, table.side(0).deck.size))
        assertEquals("88", table.numbers(table.side(0).hand).first())
        assertWholeDecks(table.state)
        assertEquals(emptyList<String>(), swapping(hand = "83 97").plays(0, "83"))
    }

    @Test fun theAttacksOfChanseyDoduoAndAlakazam() {
        fun hit(stack: String, energy: String, attack: Int, vararg flips: Boolean): Table {
            val table = Table(9, 0, Script(*flips), halves = listOf(mixed("3 48 43 32 1 7 101 101 101 80", "97"), BOOK.deck("Haymaker"))) { a, b -> listOf(
                a.side(a.pokemon(1, stack, energy), a.pokemon(3, "7"), hand = "80"), b.side(b.pokemon(2, "7", "97")))
            }
            if (attack == 1) table.play(0, "80", 1)
            table.choose(0, "attack:$attack")
            return table
        }
        val scrunch = hit("3", "97 97", 0, true)
        scrunch.choose(1, "attack:0")
        assertEquals(0, scrunch.active(0).damage)
        val edge = hit("3", "97 97 97 97", 1)
        assertEquals("Defender takes 20 off", 60, edge.active(0).damage)
        assertEquals(80, edge.state.events.filter { it.kind == Happening.Damage }.first { it.text == "attack" }.amount)
        assertEquals(10, hit("48", "97", 0, true, false).active(1).damage)
        assertEquals(listOf(60, Condition.Confused), hit("43 32 1", "101 101 101", 0, true).active(1).let { listOf(it.damage, it.condition) })
    }

    @Test fun theComputerSavesItsActiveAndAlwaysEndsItsTurn() {
        for (seed in 0L until 30) {
            val table = swapping(damage = 90, chance = Dice(seed), hand = "85")
            val brain = Computer(names.map(BOOK::deck), 0)
            var answers = 0
            while (table.state.turn == 9 && table.state.result == null) {
                assertTrue("seed $seed goes on", answers++ < 20)
                val ask = table.state.asks.first()
                table.choose(ask.player, *(if (ask.player == 0) brain.decide(table.state) else listOf(ask.options.first().key)).toTypedArray())
            }
            assertTrue("seed $seed: ${table.side(0).inPlay().map { it.damage }}", table.state.events.any { it.kind == Happening.Swap && it.pokemon == 1 })
        }
    }

    @Test fun aRandomPlayerWithDamageSwapAlsoEndsItsTurn() {
        for (seed in 0L until 200) {
            val table = swapping(damage = 90, chance = Dice(seed))
            val random = Random(seed)
            var answers = 0
            while (table.state.turn == 9 && table.state.result == null) {
                assertTrue("seed $seed", answers++ < 300)
                val ask = table.state.asks.first()
                val keys = evenly(ask.options.map { it.key }, random)
                table.choose(ask.player, *keys.shuffled(random).take(ask.min).toTypedArray())
            }
        }
    }
}
