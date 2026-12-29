package pokemon

import org.junit.Assert.*
import org.junit.Test

class BetterMachampTest {
    private val names = listOf("Better Machamp", "Better Machamp")
    private val machamp = "52 34 8"

    /** The first player attacks with [attack]. The other side has [defender] in front of [bench]. */
    private fun attacked(attack: Int = 0, attacker: String = "56", energy: String = "97", damage: Int = 0, flips: Script = Script(),
                         halves: List<List<CardDef>> = names.map(BOOK::deck), bench: String? = null, defender: (Half) -> InPlay): Table {
        val table = Table(9, 0, flips, halves = halves) { a, b -> listOf(
            a.side(a.pokemon(1, attacker, energy, damage), a.pokemon(3, "52")),
            if (bench == null) b.side(defender(b), b.pokemon(4, "61")) else b.side(defender(b), b.pokemon(4, bench)))
        }
        table.choose(0, "attack:$attack")
        return table
    }

    private fun strikes(table: Table) = table.state.events.filter { it.kind == Happening.Damage && it.text == "Strikes Back" }.map { it.pokemon to it.amount }

    @Test fun strikesBackDoesTenToTheAttacker() {
        val table = attacked { it.pokemon(2, machamp) }
        assertEquals(listOf(10, 10), listOf(table.active(1).damage, table.active(0).damage))
        assertEquals(listOf(1 to 10), strikes(table))
        assertEquals(1, table.state.player)
    }

    @Test fun strikesBackIgnoresTheWeaknessAndTheDefenderOfTheAttacker() {
        val table = Table(9, 0, decks = names) { a, b -> listOf(a.side(a.pokemon(1, "61", "97"), hand = "80"), b.side(b.pokemon(2, machamp))) }
        table.play(0, "80", 1)
        table.choose(0, "attack:0")
        assertEquals(listOf(20, 10), listOf(table.active(1).damage, table.active(0).damage))
    }

    @Test fun strikesBackIsOffWhileMachampIsAsleepConfusedOrParalyzedButNotPoisoned() {
        for (condition in Condition.values()) {
            val table = attacked(flips = Script(true)) { it.pokemon(2, machamp).copy(condition = condition) }
            assertEquals("$condition", listOf(10, 0), listOf(table.active(1).damage, table.active(0).damage))
        }
        assertEquals(10, attacked { it.pokemon(2, machamp).copy(poisoned = true) }.active(0).damage)
    }

    @Test fun strikesBackAlsoAnswersTheAttackThatParalyzesMachamp() {
        val table = attacked(attacker = "20", energy = "100", flips = Script(true),
            halves = listOf(mixed("20 100 52", "97"), BOOK.deck("Better Machamp"))) { it.pokemon(2, machamp) }
        assertEquals(Condition.Paralyzed, table.active(1).condition)
        assertEquals(10, table.active(0).damage)
    }

    @Test fun aKnockedOutMachampStillStrikesBack() {
        val table = attacked { it.pokemon(2, machamp, damage = 90) }
        assertEquals(10, table.active(0).damage)
        assertEquals(listOf(1 to Kind.Replace, 0 to Kind.Prize), table.kinds().sortedByDescending { it.first })
    }

    @Test fun bothActivePokemonCanFallByOneAttack() {
        val table = attacked(damage = 80) { it.pokemon(2, machamp, damage = 90) }
        assertEquals(listOf("2", "1"), table.state.events.filter { it.kind == Happening.KnockOut }.map { "${it.pokemon}" })
        assertEquals(listOf(1 to Kind.Prize), table.kinds())
    }

    @Test fun twoMachampsDoNotStrikeBackAtEachOtherForever() {
        val table = attacked(attacker = machamp, energy = "97 97 97 97") { it.pokemon(2, machamp) }
        assertEquals(listOf(60, 10), listOf(table.active(1).damage, table.active(0).damage))
        assertEquals(listOf(1 to 10), strikes(table))
    }

    @Test fun aBenchedMachampStrikesBackAtSelfdestruct() {
        val magnemite = listOf(mixed("53 100 100 52", "100"), BOOK.deck("Better Machamp"))
        val table = Table(9, 0, Script(), halves = magnemite) { a, b -> listOf(
            a.side(a.pokemon(1, "53", "100 100"), a.pokemon(3, "52")), b.side(b.pokemon(2, "56"), b.pokemon(4, machamp)))
        }
        table.choose(0, "attack:1")
        assertEquals(listOf(1 to 10), strikes(table))
        assertEquals(10, table.side(1).bench.single().damage)
    }

    @Test fun ownBenchedMachampDoesNotStrikeBackAtItsOwnSide() {
        val magnemite = listOf(mixed("53 100 100 52 34 8", "100"), BOOK.deck("Better Machamp"))
        val table = Table(9, 0, Script(), halves = magnemite) { a, b -> listOf(
            a.side(a.pokemon(1, "53", "100 100"), a.pokemon(3, machamp)), b.side(b.pokemon(2, "56"), b.pokemon(4, "61")))
        }
        table.choose(0, "attack:1")
        assertEquals(emptyList<Any>(), strikes(table))
    }

    @Test fun aMachampThatHurtsItselfInConfusionDoesNotStrikeBack() {
        val confused = Table(9, 0, Script(false), names) { a, b -> listOf(
            a.side(a.pokemon(1, machamp, "97 97 97 97").copy(condition = Condition.Confused)), b.side(b.pokemon(2, "56")))
        }
        confused.choose(0, "attack:0")
        assertEquals(20, confused.active(0).damage)
    }

    @Test fun superFangDoesHalfOfWhatIsLeftRoundedUpToTen() {
        fun fang(damage: Int, plus: Boolean = false): Int {
            val table = Table(9, 0, Script(), halves = listOf(mixed("61 40 97 97 97 84", "97"), BOOK.deck("Better Machamp"))) { a, b -> listOf(
                a.side(a.pokemon(1, "61 40", "97 97 97"), hand = "84"), b.side(b.pokemon(2, "56", damage = damage), b.pokemon(4, "61")))
            }
            if (plus) table.play(0, "84")
            table.choose(0, "attack:1")
            return table.active(1).damage - damage
        }
        assertEquals("90, 80, 50 and 10 HP left", listOf(50, 40, 30), listOf(0, 10, 40).map { fang(it) })
        assertEquals("PlusPower comes after the half", 50, fang(10, plus = true))
    }

    @Test fun theViewsNameThePowerOfMachamp() {
        val table = attacked { it.pokemon(2, machamp) }
        val shown = boardView(emptyList(), table.game, null).table!!.sides[1].active!!
        assertEquals("Strikes Back" to true, shown.power to shown.powerWorks)
    }
}
