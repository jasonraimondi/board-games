package family

import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

class PhoneActionTest {
    private var now = 0L
    private val top = "AS AH KS KH QS QH 2D 3C 6S 9C TD".split(" ")
    private val table = FamilyTable({ now }, Holdem { top + (deck() - top.toSet()) })
    private val phones = mutableListOf<String>()

    private fun start(players: Int, setup: String) {
        repeat(players) { phones.add(table.phone("join", null).cookie!!) }
        run(setup, "deal")
    }
    private fun run(vararg commands: String) {
        for (command in commands) assertTrue(command, table.act(command, table.revision))
    }
    private fun act(seat: Int, move: String, revision: Int = table.revision) =
        table.phone("act", phones[seat - 1], revision = revision, text = move)
    private fun accept(seat: Int, move: String) = assertEquals("$seat $move", 200, act(seat, move).status)
    private fun board() = Json.parseToJsonElement(table.board()).jsonObject
    private fun phone(seat: Int) = Json.parseToJsonElement(table.phone("status", phones[seat - 1]).body).jsonObject
    private fun state(): String {
        val view = board()
        val stacks = view.getValue("seats").jsonArray.map { it.jsonObject["stack"].toString() }
        return "${view.getValue("action").jsonPrimitive.content} ${view["actor"]} pot ${view["pot"]} stacks ${stacks.joinToString(" ")}"
    }
    private fun choices(seat: Int) = phone(seat).getValue("choices").jsonArray.joinToString(" ") { it.jsonPrimitive.content }
    private fun limits(seat: Int) = phone(seat).let { "call ${it["call"]} from ${it["minTo"]} to ${it["maxTo"]}" }

    @Test fun everyBettingActionWorksFromThePhone() {
        start(3, "setup:1000:5:10")
        assertEquals("betting 1 pot 15 stacks 1000 995 990", state())
        assertEquals("fold call raise allin", choices(1))
        assertEquals("call 10 from 20 to 1000", limits(1))
        accept(1, "call")
        assertEquals("betting 2 pot 25 stacks 990 995 990", state())
        accept(2, "raise:40")
        assertEquals("betting 3 pot 60 stacks 990 960 990", state())
        accept(3, "fold")
        accept(1, "call")
        assertEquals("flop 0 pot 90 stacks 960 960 990", state())
        run("flop")
        accept(2, "check")
        assertEquals("fold check bet allin", choices(1))
        accept(1, "bet:25")
        assertEquals("betting 2 pot 115 stacks 935 960 990", state())
        accept(2, "allin")
        assertEquals("betting 1 pot 1075 stacks 935 0 990", state())
        assertEquals("fold call allin", choices(1))
        accept(1, "call")
        assertEquals("turn 0 pot 2010 stacks 0 0 990", state())
    }

    @Test fun onlyTheActingSeatMayActAndOnlyForItself() {
        start(3, "setup:1000:5:10")
        val before = state()
        for (move in listOf("call", "fold", "allin", "raise:40", "call:1", "raise:1:40")) {
            assertEquals(move, 422, act(2, move).status)
        }
        assertEquals("", choices(2))
        for (token in listOf(null, "unknown")) {
            assertEquals(403, table.phone("act", token, revision = table.revision, text = "call").status)
        }
        assertEquals(before, state())
    }

    @Test fun phonesCannotUseTheControlsOfBoard() {
        start(3, "setup:1000:5:10:15")
        for (move in listOf("deal", "flop", "turn", "river", "end", "setup:10:1:2", "remove:2", "show2", "stop", "again", "close", "")) {
            assertEquals(move, 403, act(1, move).status)
        }
        for (seat in 1..3) accept(seat, if (seat == 3) "check" else "call")
        val ready = state()
        assertEquals("flop 0 pot 30 stacks 990 990 990", ready)
        assertEquals(403, act(1, "flop").status)
        assertEquals(422, act(1, "check").status)
        assertEquals(ready, state())
    }

    @Test fun illegalAmountsChangeNothing() {
        start(2, "setup:1000:5:10")
        val before = table.revision
        for (move in listOf("raise:19", "raise:1001", "raise:0", "raise:-20", "raise", "raise:", "raise:x", "raise:20:20",
            "raise:99999999999999999999", "bet:20", "check", "call:5", "allin:1000", "fold:2")) {
            assertEquals(move, 422, act(1, move).status)
        }
        assertEquals(before, table.revision)
        assertEquals("betting 1 pot 15 stacks 995 990", state())
        accept(1, "raise:20")
        assertEquals("betting 2 pot 30 stacks 980 990", state())
    }

    @Test fun theFirstOfBoardAndPhoneCounts() {
        start(2, "setup:1000:5:10")
        val first = table.revision
        run("call:1")
        assertEquals(409, act(1, "call", first).status)
        assertEquals(409, act(1, "fold", first).status)
        assertEquals("betting 2 pot 20 stacks 990 990", state())
        val second = table.revision
        accept(2, "check")
        assertFalse(table.act("check:2", second))
        run("flop")
        assertFalse(table.act("check:2", second))
        assertEquals(409, act(2, "fold", second).status)
        assertEquals("betting 2 pot 20 stacks 990 990", state())
    }

    @Test fun aResendIsAnsweredButNeverBetsTwice() {
        start(2, "setup:1000:5:10")
        val sent = table.revision
        assertEquals(200, act(1, "raise:40", sent).status)
        assertEquals(200, act(1, "raise:40", sent).status)
        assertEquals(409, act(1, "raise:60", sent).status)
        assertEquals("betting 2 pot 50 stacks 960 990", state())
        accept(2, "raise:80")
        assertEquals(200, act(1, "raise:40", sent).status)
        assertEquals("betting 1 pot 120 stacks 960 920", state())
        accept(1, "call")
        run("flop")
        val round = table.revision
        accept(2, "check")
        accept(1, "check")
        run("turn")
        assertEquals(200, act(2, "check", round).status)
        assertEquals("betting 2 pot 160 stacks 920 920", state())
    }

    @Test fun aShortAllInDoesNotReopenRaising() {
        start(2, "setup:100:5:10")
        accept(1, "fold")
        run("end", "deal")
        assertEquals("betting 2 pot 15 stacks 85 100", state())
        accept(2, "raise:90")
        assertEquals("fold call allin", choices(1))
        assertEquals(422, act(1, "raise:95").status)
        accept(1, "allin")
        assertEquals("betting 2 pot 185 stacks 0 15", state())
        assertEquals("fold call", choices(2))
        assertEquals(422, act(2, "allin").status)
        accept(2, "call")
        assertEquals("flop 0 pot 190 stacks 0 10", state())
    }

    @Test fun aRemovedPlayerCannotAct() {
        start(3, "setup:1000:5:10")
        val gone = phones[0]
        run("remove:1")
        val left = state()
        assertEquals(410, act(1, "call").status)
        phones[0] = table.phone("join", gone).cookie!!
        assertEquals(422, act(1, "call").status)
        assertEquals("betting 2 pot 15 stacks 995 990", left)
        assertEquals("betting 2 pot 15 stacks 1000 995 990", state())
    }

    @Test fun aPhoneActionKeepsTheNightClockRunning() {
        start(2, "setup:1000:5:10:1")
        repeat(57) {
            now += 1000
            table.board()
        }
        now += 1500
        accept(1, "call")
        now += 1500
        assertEquals("0", board().getValue("night").jsonObject["wait"].toString())
        assertEquals("5 10", phone(2).let { "${it["small"]} ${it["big"]}" })
        accept(2, "raise:20")
        assertEquals("betting 1 pot 30 stacks 990 980", state())
        accept(1, "fold")
        run("end")
        assertEquals("10 20", phone(2).let { "${it["small"]} ${it["big"]}" })
    }

    @Test fun phoneDataHoldsNoHiddenCard() {
        start(3, "setup:1000:5:10")
        fun leaked(hidden: List<String>) = (1..3).flatMap { seat ->
            val body = table.phone("status", phones[seat - 1]).body
            hidden.filter { "\"$it\"" in body }
        }
        assertEquals(emptyList<String>(), leaked(top))
        accept(1, "call")
        accept(2, "call")
        assertFalse(act(3, "check").body.contains("\"QS\""))
        run("flop")
        assertEquals("[\"2D\",\"3C\",\"6S\"]", phone(1)["community"].toString())
        assertEquals(emptyList<String>(), leaked(top - setOf("2D", "3C", "6S")))
    }

    @Test fun aPlayerWithoutChipsChoosesForTheirOwnSeatOnly() {
        start(2, "setup:100:5:10")
        accept(1, "allin")
        accept(2, "call")
        run("flop", "turn", "river")
        assertEquals("", choices(2))
        assertEquals(422, act(2, "refill").status)
        run("end")
        assertEquals("deal 0 pot 0 stacks 200 0", state())
        assertEquals("", choices(1))
        assertEquals(422, act(1, "refill:2").status)
        assertEquals(422, act(1, "refill").status)
        assertEquals("refill sitout", choices(2))
        accept(2, "sitout")
        assertEquals("refill", choices(2))
        accept(2, "refill")
        assertEquals("deal 0 pot 0 stacks 200 100", state())
        assertEquals("", choices(2))
    }

    @Test fun aNightOffersOneRefillOrOutOnThePhone() {
        start(3, "setup:100:5:10:15")
        accept(1, "allin")
        accept(2, "allin")
        accept(3, "allin")
        run("flop", "turn", "river", "end")
        assertEquals("deal 0 pot 0 stacks 300 0 0", state())
        assertEquals("refill out", choices(2))
        assertEquals(422, act(2, "sitout").status)
        accept(2, "refill")
        accept(3, "out")
        assertEquals("deal 0 pot 0 stacks 300 100 0", state())
        assertEquals("", choices(3))
        assertEquals(422, act(3, "refill").status)
    }
}
