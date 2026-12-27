package family

import org.junit.Assert.*
import org.junit.Test

class RankingTest {
    private fun rank(cards: String) = bestFive(cards.split(" "))

    @Test fun namesTheHandAndPicksItsFiveCards() {
        val cases = listOf(
            Triple("AS KS 2D QS JS TS 3H", "Royal flush", "AS KS QS JS TS"),
            Triple("2S 3S 4S 5S 6S TD AC", "Straight flush", "2S 3S 4S 5S 6S"),
            Triple("KS KD KH KC 2C 3C AH", "Four Kings", "KS KD KH KC AH"),
            Triple("KS KD KH 5D 5H 2S TC", "Full house, Kings and Fives", "KS KD KH 5D 5H"),
            Triple("AS 2S 3S 7S 8S 9D TC", "Flush", "AS 2S 3S 7S 8S"),
            Triple("AS 2C 3S 4C 5H 9C TS", "Straight", "AS 2C 3S 4C 5H"),
            Triple("6S 6D 6H KS 8H 7C 2S", "Three Sixes", "6S 6D 6H KS 8H"),
            Triple("KS 4H KH 9C 8D 5S 5D", "Two pair, Kings and Fives", "KS KH 9C 5S 5D"),
            Triple("AS AD KH QS 8H", "Pair of Aces", "AS AD KH QS 8H"),
            Triple("AS KD 8H 7C 4H 3S", "Ace high", "AS KD 8H 7C 4H")
        )
        for ((cards, name, five) in cases) {
            val best = bestHand(cards.split(" "))
            assertEquals(name, best.name)
            assertEquals(five.split(" "), best.cards)
        }
    }

    @Test fun categoriesWheelAndKickers() {
        val ordered = listOf(
            "AS KD 8H 7C 4H 3S 2D",
            "AS AD KH QS 8H 7C 2S",
            "AS AD KH KS 8H 7C 2S",
            "AS AD AH KS 8H 7C 2S",
            "AS 2C 3S 4C 5H 9C TS",
            "2D 3C 4D 5S 6C TH JS",
            "AS 2S 3S 7S 8S 9D TC",
            "KS KD KH 7D 7H 2S TC",
            "KS KD KH KC 2C 3C AH",
            "2S 3S 4S 5S 6S TD AC"
        ).map(::rank)
        assertTrue(ordered.zipWithNext().all { (a, b) -> a < b })
        assertTrue(rank("AS AD KH QS 8H 7C 2S") > rank("AS AD KH QS 7H 5C 2S"))
        assertTrue(rank("AS AD AH KS KD KH 2S") > rank("KS KD KH AS AD 3C 2S"))
        assertEquals(rank("AS KS QS JS TS 9D 8H"), rank("AS KS QS JS TS 2D 3H"))
        assertTrue(rank("2H 3H 4H 7H 8H 9H KH") > rank("2H 3H 4H 7H 8H 9H QH"))
        assertTrue(rank("AS AD KH KS QH 7C 2S") > rank("AS AD KH KS JH 7C 2S"))
    }
}
