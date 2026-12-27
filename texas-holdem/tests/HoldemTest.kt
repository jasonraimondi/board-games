package family

import org.junit.Assert.*
import org.junit.Test

class HoldemTest {
    private fun Holdem.play(action: String, present: List<Int> = emptyList()) = act(action, revision, present)

    @Test fun sixPlayersNeverShareCardsAndNextDealReplacesEverything() {
        var deals = 0
        val game = Holdem { if (deals++ == 0) deck() else deck().reversed() }
        val six = (1..6).toList()
        six.forEach(game::reserve)
        assertTrue(game.play("setup:1000:5:10"))
        assertTrue(game.play("deal", six))
        for (n in listOf(4, 5, 6, 1, 2)) assertTrue(game.play("call:$n"))
        assertTrue(game.play("check:3"))
        val pairs = six.flatMap { game.peek(it) }
        for (action in listOf("flop", "turn", "river")) {
            assertTrue(game.play(action))
            for (n in listOf(2, 3, 4, 5, 6, 1)) assertTrue(game.play("check:$n"))
        }
        assertEquals(17, (pairs + game.community).toSet().size)
        assertFalse(game.play("show3"))
        assertEquals(listOf("5S", "6S"), game.shown(3))
        assertTrue(game.play("show4"))
        val previous = game.request(4)!!
        assertTrue(game.play("end"))
        assertTrue(game.play("deal", listOf(1, 3)))
        assertEquals(listOf("KC", "QC"), game.peek(1))
        assertTrue(game.peek(2).isEmpty())
        assertFalse(game.reply(4, 1, previous, true))
        assertTrue(game.community.isEmpty())
    }

    @Test fun handProgressionAndDisclosure() {
        val top = "AS 2S 3S 4S 5S 6S 7H KD 9C".split(" ")
        val game = Holdem { top + (deck() - top.toSet()) }
        game.reserve(2)
        game.reserve(5)
        assertTrue(game.play("setup:10:5:10"))
        assertFalse(game.play("deal", emptyList()))
        assertFalse(game.play("deal", listOf(2)))
        assertTrue(game.play("deal", listOf(2, 5)))
        assertEquals(listOf("AS", "2S"), game.peek(2))
        assertEquals(listOf("3S", "4S"), game.peek(5))
        assertTrue(game.peek(6).isEmpty())
        assertTrue(game.community.isEmpty())
        assertFalse(game.play("show2"))
        assertFalse(game.play("turn"))
        assertFalse(game.play("flop"))
        assertTrue(game.play("call:2"))
        assertTrue(game.play("flop"))
        assertFalse(game.play("flop"))
        assertEquals(listOf("5S", "6S", "7H"), game.community)
        assertTrue(game.play("turn"))
        assertEquals(4, game.community.size)
        assertTrue(game.play("river"))
        assertEquals("9C", game.community.last())
        assertFalse(game.play("show6"))
        assertTrue(game.play("show2"))
        val request = game.request(2)!!
        assertFalse(game.reply(5, 1, request, true))
        assertTrue(game.reply(2, 1, request, false))
        assertTrue(game.shown(2).isEmpty())
        assertTrue(game.play("show2"))
        assertFalse(game.reply(2, 1, request, true))
        val next = game.request(2)!!
        assertTrue(game.reply(2, 1, next, true))
        assertFalse(game.reply(2, 1, next, true))
        assertEquals(listOf("AS", "2S"), game.shown(2))
        assertFalse(game.play("show5"))
        assertEquals(listOf("3S", "4S"), game.shown(5))
        assertTrue(game.play("end"))
        assertTrue(game.shown(5).isEmpty())
        assertTrue(game.shown(2).isEmpty())
        assertTrue(game.peek(5).isEmpty())
        assertTrue(game.community.isEmpty())
        assertFalse(game.act("deal", 0, listOf(2, 5)))
    }
}
