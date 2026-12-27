package family

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.json.*

class FamilyTableTest {
    private var now = 0L
    private val top = "AS 2S 3S 4S 5S 6S 7H KD 9C".split(" ")
    private val table = FamilyTable({ now }, Holdem { top + (deck() - top.toSet()) })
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
        assertTrue(table.board().contains("3S"))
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
        assertTrue(play("end"))
        assertFalse(table.board().contains("AS"))
        assertEquals(204, table.phone("leave", a, 2).status)
        assertEquals(403, table.phone("join", a).status)
        assertEquals("1", body(table.phone("join", null))["seat"].toString())
    }

    private fun rename(token: String?, text: String) = table.phone("name", token, text = text).status
    private fun names() = Json.parseToJsonElement(table.board()).jsonObject["seats"]!!.jsonArray
        .map { it.jsonObject["name"]?.jsonPrimitive?.content }

    @Test fun onlyTheSeatHolderSetsChangesAndClearsItsName() {
        val a = join()
        val b = join()
        assertEquals(listOf("", ""), names())
        assertEquals(200, rename(a, "  Dad "))
        assertEquals(200, rename(b, "Dad"))
        assertEquals(listOf("Dad", "Dad"), names())
        assertEquals(200, rename(a, "Papa"))
        assertEquals("Papa", body(table.phone("status", a))["name"]!!.jsonPrimitive.content)
        assertEquals(403, rename(null, "Mallory"))
        assertEquals(403, rename("unknown", "Mallory"))
        assertEquals(listOf("Papa", "Dad"), names())
        assertEquals(200, rename(a, "   "))
        assertEquals(listOf("", "Dad"), names())
    }

    @Test fun nameLimitsKeepTheOldNameAndEscapeMarkup() {
        val a = join()
        assertEquals(200, rename(a, "Christopher1"))
        for (bad in listOf("Christopher12", "Al\nBo", "Al\u0000", "Al\u202eBo", "Al\u200bBo", "Al\uD83C\uDCA1",
            "\u6f22\u5b57", "\uFFFD", "Z\u0335\u0321")) {
            assertEquals(bad, 422, rename(a, bad))
        }
        assertEquals(listOf("Christopher1"), names())
        for ((sent, kept) in listOf("Zoe\u0308" to "Zo\u00eb", "O\u2019Neil" to "O\u2019Neil",
            "\u0416\u0435\u043d\u044f" to "\u0416\u0435\u043d\u044f", "<b>\"\\</b>" to "<b>\"\\</b>")) {
            assertEquals(200, rename(a, sent))
            assertEquals(listOf(kept), names())
        }
    }

    @Test fun nameSurvivesRescanButNotAFreedSeat() {
        val a = join()
        rename(a, "Grandma")
        assertTrue(play("setup:100:5:10"))
        now += 60_000
        assertEquals("Grandma", body(table.phone("join", a))["name"]!!.jsonPrimitive.content)
        assertEquals(204, table.phone("leave", a, 0).status)
        val next = table.phone("join", null)
        assertEquals("1", body(next)["seat"].toString())
        assertEquals("", body(next)["name"]!!.jsonPrimitive.content)
        assertEquals(403, rename(a, "Grandma"))
        assertEquals(listOf(""), names())
    }

    @Test fun renamingDoesNotInvalidateABoardAction() {
        val a = join()
        join()
        assertTrue(play("setup:100:5:10"))
        assertTrue(play("deal"))
        val revision = table.revision
        assertEquals(200, rename(a, "Dad"))
        assertTrue(table.act("call:1", revision))
    }

    @Test fun onlyTheActingPhoneSeesItsTurn() {
        val a = join()
        val b = join()
        fun turns() = listOf(a, b).map { body(table.phone("status", it))["turn"].toString() }
        assertTrue(play("setup:100:5:10"))
        assertEquals(listOf("false", "false"), turns())
        assertTrue(play("deal"))
        assertEquals(listOf("true", "false"), turns())
        assertTrue(play("call:1"))
        assertEquals(listOf("false", "true"), turns())
        assertTrue(play("check:2"))
        assertEquals(listOf("false", "false"), turns())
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
