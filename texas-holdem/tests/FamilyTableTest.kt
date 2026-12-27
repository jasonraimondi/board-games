package family

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.json.*

class FamilyTableTest {
    private var now = 0L
    private val table = FamilyTable({ now }, Holdem { deck() })
    private fun join() = table.phone("join", null).cookie!!
    private fun body(reply: Reply) = Json.parseToJsonElement(reply.body).jsonObject

    private fun play(action: String) = table.act(action, table.revision)

    @Test fun boardCommandsRequireFreshRevisionAndNeverComeFromPhones() {
        val a = join()
        join()
        assertTrue(play("setup:100:5:10"))
        assertEquals("2", Json.parseToJsonElement(table.board()).jsonObject["dealCount"].toString())
        assertTrue(play("deal"))
        val version = table.revision
        val view = Json.parseToJsonElement(table.board()).jsonObject
        assertEquals("1", view["actor"].toString())
        assertEquals("15", view["pot"].toString())
        assertEquals("20", view["minTo"].toString())
        assertEquals(403, table.phone("allin:1", a, 1).status)
        assertTrue(play("call:1"))
        assertFalse(table.act("check:2", version))
        assertTrue(play("check:2"))
        assertTrue(play("flop"))
        assertTrue(play("bet:2:20"))
        assertTrue(play("fold:1"))
        val end = Json.parseToJsonElement(table.board()).jsonObject
        assertEquals("end", end["action"]!!.jsonPrimitive.content)
        assertEquals("uncontested", end["result"]!!.jsonPrimitive.content)
        assertEquals("20", end["payouts"]!!.jsonArray.single().jsonObject["amount"].toString())
        assertFalse(table.board().contains("AS"))
        assertFalse(table.board().contains("3S"))
    }

    @Test fun absentLateResumeAndPrivateDelivery() {
        val a = join()
        val b = join()
        val c = join()
        assertTrue(play("setup:10:5:10"))
        now = 6000
        assertFalse(play("deal"))
        table.phone("status", a)
        assertFalse(play("deal"))
        table.phone("status", b)
        assertTrue(play("deal"))
        assertEquals(409, table.phone("leave", a, 1).status)
        assertEquals(403, table.phone("peek", "unknown", 1).status)
        assertEquals(409, table.phone("peek", c, 1).status)
        assertEquals(409, table.phone("peek", join(), 1).status)
        assertEquals(409, table.phone("peek", a, 0).status)
        assertEquals("[\"AS\",\"2S\"]", table.phone("peek", a, 1).body)
        assertEquals("[\"3S\",\"4S\"]", table.phone("peek", b, 1).body)
        assertFalse(table.board().contains("AS"))
        assertFalse(table.phone("status", a).body.contains("AS"))
        now += 6000
        assertEquals("1", body(table.phone("join", a))["seat"].toString())
        assertEquals("[\"AS\",\"2S\"]", table.phone("peek", a, 1).body)
        for (action in listOf("call:1", "flop", "turn", "river", "show1")) assertTrue(play(action))
        val id = body(table.phone("status", a))["request"].toString().toInt()
        assertEquals(409, table.phone("show", b, 1, id).status)
        assertFalse(table.board().contains("AS"))
        assertEquals(200, table.phone("show", a, 1, id).status)
        assertTrue(table.board().contains("AS"))
        assertFalse(table.board().contains("3S"))
        assertTrue(play("end"))
        assertFalse(table.board().contains("AS"))
        assertEquals(204, table.phone("leave", a, 2).status)
        assertEquals(403, table.phone("join", a).status)
        assertEquals("1", body(table.phone("join", null))["seat"].toString())
    }

    @Test fun fullTableResumeAndFreshHand() {
        assertTrue(play("setup:1000:5:10"))
        val tokens = List(6) { join() }
        assertEquals(409, table.phone("join", null).status)
        assertEquals("6", body(table.phone("join", tokens.last()))["seat"].toString())
        assertTrue(play("deal"))
        val all = tokens.flatMap { Json.parseToJsonElement(table.phone("peek", it, 1).body).jsonArray }
        assertEquals(12, all.toSet().size)
        assertEquals(52, deck().toSet().size)
    }
}
