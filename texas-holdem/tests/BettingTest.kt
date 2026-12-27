package family

import org.junit.Assert.*
import org.junit.Test

class BettingTest {
    private fun round(vararg amounts: Int): Betting {
        val stacks = amounts.indices.associate { it + 1 to amounts[it].toLong() }.toMutableMap()
        return Betting(stacks, stacks.keys.toList(), 1, 5, 10)
    }

    @Test fun everyLegalSequenceConservesChipsAndEnds() {
        val random = kotlin.random.Random(621)
        repeat(500) {
            val size = random.nextInt(2, 7)
            val stacks = (1..size).associateWith { random.nextLong(1, 301) }.toMutableMap()
            val initial = stacks.values.sum()
            val b = Betting(stacks, stacks.keys.toList(), random.nextInt(1, size + 1), 5, 10)
            for (street in 0..3) {
                if (street > 0) b.nextStreet()
                var moves = 0
                while (b.actor != 0) {
                    assertTrue(++moves < 200)
                    if (random.nextInt(12) == 0) {
                        b.forfeit(b.live.random(random))
                        assertEquals(initial, stacks.values.sum() + b.pot)
                        continue
                    }
                    val choice = b.choices.random(random)
                    val to = if (choice in listOf("bet", "raise")) random.nextLong(b.minTo, b.maxTo + 1) else null
                    assertTrue(b.move(b.actor, choice, to))
                    assertTrue(stacks.values.all { it >= 0 })
                    assertEquals(initial, stacks.values.sum() + b.pot)
                }
                if (b.live.size == 1) break
            }
            b.pay(b.live.associateWith { random.nextInt(3) })
            assertTrue(b.payouts.all { pot -> pot.awards.keys.all { winner -> winner in b.live } })
            assertEquals(initial, stacks.values.sum())
        }
    }

    @Test fun headsUpButtonActsFirstAndBigBlindHasOption() {
        val b = round(100, 100)
        assertEquals(1, b.actor)
        assertEquals(5L, b.call)
        assertFalse(b.move(2, "check"))
        assertFalse(b.move(1, "check"))
        assertFalse(b.move(1, "raise", 19))
        assertTrue(b.move(1, "call"))
        assertEquals(2, b.actor)
        assertTrue(b.move(2, "raise", 25))
        assertEquals(40L, b.minTo)
        assertTrue(b.move(1, "call"))
        assertEquals(0, b.actor)
        assertEquals(50L, b.pot)
        b.nextStreet()
        assertEquals(2, b.actor)
        assertFalse(b.move(2, "bet", 9))
        assertTrue(b.move(2, "bet", 20))
        assertTrue(b.move(1, "fold"))
        assertEquals(20L, b.entries.getValue(2).refund)
        b.pay(emptyMap())
        assertEquals(mapOf(1 to 75L, 2 to 125L), b.stacks)
        assertEquals(50L, b.payouts.single().amount)
        assertEquals(0L, b.pot)
    }

    @Test fun shortRaiseDoesNotReopenButCumulativeFullRaiseDoes() {
        val first = round(100, 15, 100)
        assertTrue(first.move(1, "call"))
        assertTrue(first.move(2, "allin"))
        assertEquals(25L, first.minTo)
        assertTrue(first.move(3, "call"))
        assertFalse(first.move(1, "raise", 30))
        assertFalse(first.move(1, "allin"))
        assertTrue(first.move(1, "call"))
        val b = round(15, 20, 100, 100)
        assertTrue(b.move(4, "call"))
        assertTrue(b.move(1, "allin"))
        assertTrue(b.move(2, "allin"))
        assertTrue(b.move(3, "call"))
        assertTrue(b.move(4, "raise", 30))
        assertTrue(b.move(3, "call"))
        assertEquals(95L, b.pot)
    }

    @Test fun sidePotsDryActionAndShortBlind() {
        val b = round(20, 50, 100)
        assertTrue(b.move(1, "allin"))
        assertTrue(b.move(2, "allin"))
        assertFalse(b.move(3, "allin"))
        assertFalse(b.move(3, "raise", 90))
        assertTrue(b.move(3, "call"))
        b.nextStreet()
        assertEquals(0, b.actor)
        b.pay(mapOf(1 to 3, 2 to 1, 3 to 2))
        assertEquals(listOf(60L, 60L), b.payouts.map { it.amount })
        assertEquals(mapOf(1 to 60L, 2 to 0L, 3 to 110L), b.stacks)
        val short = round(100, 3)
        assertEquals(0, short.actor)
        assertEquals(6L, short.pot)
        assertEquals(2L, short.entries.getValue(1).refund)
    }

    @Test fun noExcessRaiseWhenNeitherOpponentCanCoverTheCurrentBet() {
        val b = round(20, 100, 15)
        assertTrue(b.move(1, "allin"))
        assertEquals(listOf("fold", "call"), b.choices)
        assertFalse(b.move(2, "raise", 30))
        assertTrue(b.move(2, "call"))
        assertTrue(b.move(3, "allin"))
        assertEquals(55L, b.pot)
        assertEquals(0, b.actor)
    }

    @Test fun aShortOpeningAllInDoesNotReopenForSomeoneWhoAlreadyActed() {
        val b = round(100, 100, 15)
        assertTrue(b.move(1, "call"))
        assertTrue(b.move(2, "call"))
        assertTrue(b.move(3, "check"))
        b.nextStreet()
        assertTrue(b.move(2, "check"))
        assertTrue(b.move(3, "allin"))
        assertEquals(15L, b.minTo)
        assertTrue("raise" in b.choices)
        assertTrue(b.move(1, "call"))
        assertFalse(b.move(2, "raise", 15))
        assertTrue(b.move(2, "call"))
    }

    @Test fun sixDifferentStacksProduceFivePotsWithIndependentWinners() {
        val b = round(10, 20, 30, 40, 50, 60)
        assertTrue(b.move(4, "allin"))
        assertTrue(b.move(5, "allin"))
        assertTrue(b.move(6, "call"))
        for (seat in 1..3) assertTrue(b.move(seat, "allin"))
        assertEquals(0, b.actor)
        val ranks = mapOf(1 to 6, 2 to 5, 3 to 4, 4 to 4, 5 to 2, 6 to 1)
        b.pay(ranks)
        assertEquals(listOf(60L, 50L, 40L, 30L, 20L), b.payouts.map { it.amount })
        assertEquals(mapOf(3 to 20L, 4 to 20L), b.payouts[2].awards)
        assertThrows(IllegalStateException::class.java) { b.pay(ranks) }
        assertEquals(listOf(60L, 50L, 20L, 50L, 20L, 10L), (1..6).map { b.stacks[it] })
    }

    @Test fun foldedMoneyAndOddChipLeftOfButton() {
        val b = round(100, 100, 100)
        assertTrue(b.move(1, "call"))
        assertTrue(b.move(2, "fold"))
        assertTrue(b.move(3, "check"))
        b.pay(mapOf(1 to 5, 3 to 5))
        assertEquals(mapOf(1 to 102L, 2 to 95L, 3 to 103L), b.stacks)
        assertEquals(25L, b.payouts.single().amount)
    }
}
