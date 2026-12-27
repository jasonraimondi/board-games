package symbols

import org.junit.Assert.*
import org.junit.Test

class TableTest {
    @Test fun simultaneousClaimsAndLeave() {
        val table = Table()
        val pool = java.util.concurrent.Executors.newFixedThreadPool(7)
        try {
            val start = java.util.concurrent.CyclicBarrier(7)
            val seats = (1..7).map { pool.submit<Seat?> { start.await(); table.join(null) } }
                .mapNotNull { it.get() }.sortedBy { it.number }
            assertEquals(listOf(1, 2, 3, 4, 5, 6), seats.map { it.number })
            assertEquals(6, seats.map { it.symbol }.toSet().size)
            assertNull(table.join(null))
            val old = seats[2]
            assertEquals(old, table.join(old.token))
            assertNull(Table().join(old.token))
            assertTrue(table.leave(old.token))
            assertNull(table.join(old.token))
            val replacement = table.join(null)!!
            assertEquals(3, replacement.number)
            assertNotEquals(old.token, replacement.token)
        } finally {
            pool.shutdownNow()
        }
    }

    @Test fun independentSeatsAndResume() {
        val table = Table()
        val a = table.join(null)!!
        val b = table.join(null)!!
        assertEquals(1, a.number)
        assertEquals(2, b.number)
        assertNotEquals(a.token, b.token)
        assertNotEquals(a.symbol, b.symbol)
        assertEquals(a, table.join(a.token))
    }
}
