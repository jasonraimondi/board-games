package family

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.json.*

class PokerGameTest {
    private val game = Holdem {
        val top = "AS AH KS KH QS QH 2D 3C 6S 9C TD".split(" ")
        top + (deck() - top.toSet())
    }

    private fun play(vararg commands: String) {
        for (command in commands) assertTrue(command, game.act(command, game.revision, game.stacks.keys.toList()))
    }

    @Test fun unequalStacksCreateTwoPotsWithDifferentWinners() {
        val top = "AS AH QS QH KS KH 2D 3C 6S 9C TD".split(" ")
        val table = FamilyTable(game = Holdem { top + (deck() - top.toSet()) })
        val tokens = List(3) { table.phone("join", null).cookie!! }
        fun run(vararg commands: String) {
            for (command in commands) assertTrue(command, table.act(command, table.revision))
        }
        fun state() = Json.parseToJsonElement(table.board()).jsonObject
        fun balances() = state()["seats"]!!.jsonArray.map { it.jsonObject["stack"]!!.jsonPrimitive.long }
        run("setup:100:5:10", "deal", "raise:1:30", "fold:2", "call:3", "flop", "bet:3:50", "fold:1")
        assertEquals(listOf(70L, 95L, 135L), balances())
        assertEquals("50", state()["seats"]!!.jsonArray[2].jsonObject["refund"].toString())
        run("end", "deal", "allin:2", "call:3", "call:1")
        assertEquals("260", state()["pot"].toString())
        run("flop", "turn", "river")
        assertEquals(listOf(210L, 0L, 90L), balances())
        val pots = state()["payouts"]!!.jsonArray
        assertEquals(listOf(210L, 50L), pots.map { it.jsonObject["amount"]!!.jsonPrimitive.long })
        assertEquals(listOf(1, 3), pots.map {
            it.jsonObject["awards"]!!.jsonArray.single().jsonObject["seat"]!!.jsonPrimitive.int
        })
        assertTrue(table.board().contains("AS"))
        assertTrue(table.board().contains("KS"))
        assertFalse(table.board().contains("QS"))
        assertFalse(table.phone("status", tokens[1]).body.contains("AS"))
        run("end", "sitout:2", "deal")
        assertEquals("1", state()["button"].toString())
        assertEquals("3", state()["bigBlind"].toString())
        assertEquals(409, table.phone("peek", tokens[1], 5).status)
        run("fold:1", "end", "refill:2")
        assertEquals(listOf(205L, 100L, 95L), balances())
    }

    @Test fun sharedBoardSplitsOddPotWithoutShowingTheFoldedHand() {
        val top = "2C 3H 4C 5H 6C 7H AS KS QS JS TS".split(" ")
        val hand = Holdem { top + (deck() - top.toSet()) }
        (1..3).forEach(hand::reserve)
        fun act(command: String) = assertTrue(command, hand.act(command, hand.revision, listOf(1, 2, 3)))
        for (step in listOf("setup:100:5:10", "deal", "call:1", "fold:2", "check:3")) act(step)
        for (street in listOf("flop", "turn", "river")) {
            act(street)
            act("check:3")
            act("check:1")
        }
        assertEquals(mapOf(3 to 13L, 1 to 12L), hand.betting!!.payouts.single().awards)
        assertEquals(listOf(1, 3), (1..3).filter { hand.shown(it).isNotEmpty() })
        assertFalse(hand.act("show2", hand.revision))
        assertFalse(hand.act("check:1", hand.revision))
        assertEquals(300L, hand.stacks.values.sum())
    }

    @Test fun setupStacksAndExchange() {
        assertEquals(Rules(1000, 5, 10), Rules())
        game.reserve(1)
        game.reserve(3)
        for (command in listOf("deal", "setup:0:5:10", "setup:1000001:1:2", "setup:40:0:10",
            "setup:40:5:5", "setup:40:10:50", "setup:1.5:1:2", "setup:40:5")) {
            assertFalse(command, game.act(command, game.revision, listOf(1, 3)))
        }
        play("setup:1000:5:10")
        game.reserve(5)
        assertEquals(mapOf(1 to 1000L, 3 to 1000L, 5 to 1000L), game.stacks)
        assertFalse(game.act("setup:500:5:10", game.revision))
        assertEquals(listOf(10L, 8L, 6L, 8L), chipMix(1000))
        for (value in 0L..1500L) {
            val (white, red, green, black) = chipMix(value)
            assertEquals(value, white + 5 * red + 25 * green + 100 * black)
        }
    }

    @Test fun uncontestedAndRotation() {
        (1..3).forEach(game::reserve)
        play("setup:100:5:10", "deal")
        val stale = game.revision
        play("fold:1", "fold:2")
        assertEquals("end", game.action)
        assertEquals(mapOf(1 to 100L, 2 to 95L, 3 to 105L), game.stacks)
        assertTrue(game.community.isEmpty())
        assertFalse(game.act("show3", game.revision))
        assertFalse(game.act("refill:2", game.revision))
        play("end", "deal")
        assertEquals(2, game.betting!!.button)
        assertFalse(game.act("fold:2", stale))
        assertEquals(2, game.betting!!.actor)
    }

    @Test fun allInRunoutBustAndRefill() {
        (1..3).forEach(game::reserve)
        play("setup:100:5:10", "deal", "allin:1", "call:2", "call:3")
        assertEquals("flop", game.action)
        assertFalse(game.act("river", game.revision))
        play("flop", "turn", "river")
        assertEquals("end", game.action)
        assertEquals(mapOf(1 to 300L, 2 to 0L, 3 to 0L), game.stacks)
        assertEquals(mapOf(1 to 300L), game.betting!!.payouts.single().awards)
        assertEquals(listOf("AS", "AH"), game.shown(1))
        assertTrue(game.shown(2).isEmpty())
        assertFalse(game.act("river", game.revision))
        play("end", "sitout:3", "refill:2")
        assertFalse(game.act("refill:2", game.revision))
        assertFalse(game.act("sitout:1", game.revision))
        assertEquals(100L, game.stacks[2])
        play("deal")
        assertFalse(game.playing(3))
        assertEquals(0L, game.stacks[3])
        assertEquals(400L, game.stacks.values.sum() + game.betting!!.pot)
    }
}
