package pokemon

import org.junit.Assert.*
import org.junit.Test

class CardsTest {
    @Test fun allDecksAreReadInFull() {
        assertEquals(74, BOOK.cards.size)
        assertEquals(List(10) { 60 }, DECKS.map { BOOK.deck(it).size })
        assertEquals(18, BOOK.deck("Brushfire").count { it.name == "Fire Energy" })
        assertEquals(12, BOOK.deck("Zap!").count { it.name == "Lightning Energy" })
        assertEquals(4, BOOK.deck("Blackout").count { it.name == "Machop" })
        assertEquals(mapOf("Hitmonchan" to 4, "Electabuzz" to 4, "Farfetch'd" to 3, "Professor Oak" to 4, "PlusPower" to 4, "Energy Removal" to 4,
            "Bill" to 3, "Gust of Wind" to 3, "Scoop Up" to 3, "Energy Retrieval" to 3, "Item Finder" to 3, "Super Energy Removal" to 3,
            "Computer Search" to 2, "Fighting Energy" to 7, "Lightning Energy" to 6, "Double Colorless Energy" to 4), copies("Haymaker"))
        assertEquals(mapOf("Blastoise" to 4, "Gyarados" to 2, "Magikarp" to 3, "Squirtle" to 4, "Wartortle" to 3, "Bill" to 4, "Computer Search" to 3,
            "Item Finder" to 3, "Pokémon Breeder" to 4, "Pokémon Trader" to 1, "Professor Oak" to 4, "Water Energy" to 25), copies("Rain Dance"))
        assertEquals(mapOf("Machop" to 4, "Onix" to 4, "Rattata" to 4, "Sandshrew" to 4, "Machoke" to 4, "Raticate" to 2, "Machamp" to 2, "Bill" to 2,
            "Computer Search" to 1, "Defender" to 3, "Gust of Wind" to 2, "Pokémon Trader" to 1, "Professor Oak" to 1, "Switch" to 2,
            "Fighting Energy" to 24), copies("Better Machamp"))
        assertEquals(mapOf("Bulbasaur" to 2, "Gastly" to 4, "Jynx" to 3, "Koffing" to 2, "Porygon" to 2, "Weedle" to 4, "Haunter" to 2, "Ivysaur" to 1,
            "Kakuna" to 2, "Beedrill" to 1, "Computer Search" to 1, "Energy Removal" to 3, "PlusPower" to 3, "Pokémon Trader" to 1, "Professor Oak" to 1,
            "Grass Energy" to 16, "Psychic Energy" to 12), copies("Dazed and Confused"))
        assertEquals(mapOf("Abra" to 4, "Kadabra" to 2, "Alakazam" to 3, "Machop" to 3, "Machoke" to 2, "Machamp" to 2, "Chansey" to 4, "Doduo" to 1,
            "Energy Retrieval" to 4, "Professor Oak" to 3, "Switch" to 3, "Item Finder" to 3, "Computer Search" to 2, "Pokémon Center" to 2,
            "Pokémon Trader" to 2, "Pokémon Breeder" to 2, "Maintenance" to 1, "Lass" to 1, "Fighting Energy" to 12, "Double Colorless Energy" to 4),
            copies("Damage Swap"))
        assertEquals(mapOf("Zapdos" to 4, "Voltorb" to 4, "Electrode" to 4, "Doduo" to 1, "Professor Oak" to 4, "Bill" to 4, "Computer Search" to 4,
            "Item Finder" to 4, "PlusPower" to 3, "Defender" to 3, "Lass" to 3, "Maintenance" to 3, "Pokémon Trader" to 2, "Energy Removal" to 2,
            "Energy Retrieval" to 1, "Scoop Up" to 1, "Full Heal" to 1, "Gust of Wind" to 1, "Lightning Energy" to 11), copies("Buzzapdos"))
        assertEquals("Squirtle", BOOK.cards.getValue("2").basic)
    }

    private fun copies(deck: String) = BOOK.deck(deck).groupingBy { it.name }.eachCount()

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
        assertEquals(listOf(0, 0), listOf("43", "50").map { BOOK.cards.getValue(it).retreat })
        assertEquals(listOf(Energy.Psychic to null, null to Energy.Fighting, Energy.Grass to Energy.Lightning, Energy.Lightning to Energy.Fighting),
            listOf("10", "50", "62", "27").map { number -> BOOK.cards.getValue(number).let { it.weakness to it.resistance } })
        assertEquals(listOf("50-", "60"), BOOK.cards.getValue("34").attacks.map { it.damage })
    }

    @Test fun everyAttackWithTextHasItsEffect() {
        val withText = BOOK.cards.values.flatMap { card -> card.attacks.filter { it.text.isNotEmpty() }.map { card.number to it.name } }
        assertEquals(57, withText.size)
        assertEquals(withText.toSet(), ATTACKS.keys)
        assertTrue(BOOK.cards.values.all { card -> card.attacks.all { it.built } })
    }
}
