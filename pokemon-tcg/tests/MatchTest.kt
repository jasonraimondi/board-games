package pokemon

import kotlinx.serialization.decodeFromString
import org.junit.Assert.*
import org.junit.Test

class MatchTest {
    private var now = 0L
    private val match = Match(BOOK, { now })
    private fun join() = match.phone("join", null).cookie!!
    private fun view(token: String) = json.decodeFromString<PhoneView>(match.phone("status", token).body)
    private fun board() = json.decodeFromString<BoardView>(match.board())
    private fun rename(token: String?, text: String) = match.phone("name", token, text).status
    private fun names() = board().players.map { it.name }

    @Test fun twoSeatsThenFull() {
        val a = join()
        assertEquals(listOf(true, false), board().players.map { it.joined })
        val b = join()
        assertEquals(listOf(0, 1), listOf(a, b).map { view(it).player })
        assertEquals(409, match.phone("join", null).status)
        assertEquals(403, match.phone("status", null).status)
        assertEquals(403, match.phone("join", "unknown").status)
        assertEquals(1, json.decodeFromString<PhoneView>(match.phone("join", b).body).player)
        now += 4000
        match.phone("status", a)
        assertEquals(listOf(true, false), board().players.map { it.present })
    }

    @Test fun onlyTheSeatHolderSetsChangesAndClearsItsName() {
        val a = join()
        val b = join()
        assertEquals(200, rename(a, "  Ash "))
        assertEquals(200, rename(b, "Ash"))
        assertEquals(listOf("Ash", "Ash"), names())
        assertEquals(403, rename(null, "Mallory"))
        assertEquals(403, rename("unknown", "Mallory"))
        assertEquals(200, rename(a, "   "))
        assertEquals(listOf("", "Ash"), names())
    }

    @Test fun nameLimitsKeepTheOldNameAndEscapeMarkup() {
        val a = join()
        assertEquals(200, rename(a, "Christopher1"))
        for (bad in listOf("Christopher12", "Al\nBo", "Al\u0000", "Al\u202eBo", "Al\u200bBo", "Al\uD83C\uDCA1",
            "\u6f22\u5b57", "\uFFFD", "Z\u0335\u0321")) {
            assertEquals(bad, 422, rename(a, bad))
        }
        assertEquals("Christopher1", names()[0])
        for ((sent, kept) in listOf("Zoe\u0308" to "Zo\u00eb", "\u0416\u0435\u043d\u044f" to "\u0416\u0435\u043d\u044f",
            "<b>\"\\</b>" to "<b>\"\\</b>")) {
            assertEquals(200, rename(a, sent))
            assertEquals(kept, names()[0])
        }
    }

    @Test fun boardSwapsSidesAndDecksAndStartsWithTwoPhones() {
        val a = join()
        assertFalse(match.act("start"))
        val b = join()
        rename(a, "Ash")
        assertTrue(match.act("swap-sides"))
        assertEquals(listOf("", "Ash"), names())
        assertEquals(1, view(a).player)
        assertTrue(match.act("swap-decks"))
        assertEquals(listOf("Brushfire", "Overgrowth"), board().players.map { it.deck })
        assertFalse(match.act("dance"))
        assertTrue(match.act("start"))
        assertFalse(match.act("swap-sides"))
        val hands = listOf(a, b).map { view(it).hand }
        assertEquals(listOf(7, 7), hands.map { it.size })
        assertTrue(hands[0].map { it.card }.all { number -> BOOK.deck("Overgrowth").any { it.number == number } })
        assertTrue(hands[1].map { it.card }.all { number -> BOOK.deck("Brushfire").any { it.number == number } })
    }
}
