package pokemon

import org.junit.Assert.*
import org.junit.Test

class CardsTest {
    @Test fun bothDecksAreReadInFull() {
        assertEquals(29, BOOK.cards.size)
        assertEquals(listOf(60, 60), DECKS.map { BOOK.deck(it).size })
        assertEquals(18, BOOK.deck("Brushfire").count { it.name == "Fire Energy" })
    }

    @Test fun printedFactsAreKept() {
        val gyarados = BOOK.cards.getValue("6")
        assertEquals(listOf(1, 100, 3), listOf(gyarados.stage, gyarados.hp, gyarados.retreat))
        assertEquals("Magikarp", gyarados.evolvesFrom)
        assertEquals(listOf(Energy.Water, Energy.Grass, Energy.Fighting), listOf(gyarados.type, gyarados.weakness, gyarados.resistance))
        assertEquals(listOf(50, 40), gyarados.attacks.map { it.base })
        assertEquals(listOf("30×", "40"), BOOK.cards.getValue("17").attacks.map { it.damage })
        assertEquals(listOf(Energy.Fire, Energy.Fire, Energy.Colorless), BOOK.cards.getValue("24").attacks[1].cost)
        assertEquals("Draw 2 cards.", BOOK.cards.getValue("91").text)
        assertEquals(Energy.Grass, BOOK.cards.getValue("99").type)
    }

    @Test fun everyAttackWithTextHasItsEffect() {
        val withText = BOOK.cards.values.flatMap { card -> card.attacks.filter { it.text.isNotEmpty() }.map { card.number to it.name } }
        assertEquals(21, withText.size)
        assertEquals(withText.toSet(), ATTACKS.keys)
        assertTrue(BOOK.cards.values.all { card -> card.attacks.all { it.built } })
    }

    @Test fun trainersOfTheNextBuildAreMarked() {
        assertEquals(BOOK.cards.values.filter { it.kind == CardKind.Trainer }.map { it.name }.toSet(),
            BOOK.cards.values.filter { !it.built }.map { it.name }.toSet())
    }
}
