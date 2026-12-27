package family

import java.io.File
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

class RemovalTest {
    private val top = "AS AH QS QH KS KH 2D 3C 6S 9C TD".split(" ")
    private val table = FamilyTable({ 0 }, Holdem { top + (deck() - top.toSet()) })
    private val unequalAllIn = arrayOf("raise:1:30", "fold:2", "call:3", "flop", "bet:3:50", "fold:1", "end", "deal",
        "allin:2", "call:3", "call:1")

    private fun join(name: String): String {
        val token = table.phone("join", null).cookie!!
        table.phone("name", token, text = name)
        return token
    }
    private fun run(vararg commands: String) {
        for (command in commands) assertTrue(command, table.act(command, table.revision))
    }
    private fun start(players: Int): List<String> {
        val tokens = listOf("Christopher1", "Dad", "Maximilianna", "Mum").take(players).map(::join)
        run("setup:100:5:10", "deal")
        return tokens
    }
    private fun board() = Json.parseToJsonElement(table.board()).jsonObject
    private fun number(key: String) = board().getValue(key).jsonPrimitive.long
    private fun action() = board().getValue("action").jsonPrimitive.content
    private fun stacks() = board().getValue("seats").jsonArray.associate {
        it.jsonObject.getValue("number").jsonPrimitive.int to it.jsonObject.getValue("stack").jsonPrimitive.long
    }
    private fun wins() = board().getValue("winners").jsonArray.map { "${it.jsonObject["seat"]} ${it.jsonObject["amount"]}" }
    private fun status(token: String) = Json.parseToJsonElement(table.phone("status", token).body).jsonObject

    @Test fun removalOnTurnFoldsAndPassesTheTurn() {
        start(3)
        run("raise:1:30", "remove:2")
        assertEquals(3L, number("actor"))
        assertEquals(45L, number("pot"))
        assertEquals(mapOf(1 to 70L, 3 to 90L), stacks())
        run("call:3")
        assertEquals("flop", action())
        assertEquals(65L, number("pot"))
    }

    @Test fun removalOffTurnKeepsTheActorAndTheirPrice() {
        start(3)
        run("remove:3")
        assertEquals(1L, number("actor"))
        assertEquals(10L, number("call"))
        assertEquals(15L, number("pot"))
        run("call:1", "call:2")
        assertEquals("flop", action())
        assertEquals(30L, number("pot"))
        assertEquals(mapOf(1 to 90L, 2 to 90L), stacks())
    }

    @Test fun removingTheHeadsUpRaiserLeavesTheirWholeBetInThePot() {
        start(2)
        run("raise:1:30", "remove:1")
        assertEquals("end", action())
        assertEquals(listOf("2 40"), wins())
        assertEquals(mapOf(2 to 130L), stacks())
        run("end")
        assertEquals("deal", action())
        assertEquals(1L, number("dealCount"))
        assertFalse(table.act("deal", table.revision))
    }

    @Test fun removingTheHeadsUpCallerReturnsTheUncalledRaise() {
        start(2)
        run("raise:1:30", "remove:2")
        assertEquals(listOf("1 20"), wins())
        assertEquals(mapOf(1 to 110L), stacks())
    }

    @Test fun removalBetweenStreetsAwardsTheLastPlayer() {
        start(2)
        run("call:1", "check:2", "remove:2")
        assertEquals("end", action())
        assertEquals(listOf("1 20"), wins())
        assertEquals(mapOf(1 to 110L), stacks())
    }

    @Test fun removedAllInPlayerStillFundsBothPots() {
        start(3)
        run(*unequalAllIn, "remove:2", "flop", "turn", "river")
        assertEquals(listOf("1 210", "3 50"), wins())
        assertEquals(mapOf(1 to 210L, 3 to 90L), stacks())
    }

    @Test fun removingTheShortStackLeavesOnePotForTheOthers() {
        start(3)
        run(*unequalAllIn, "remove:1", "flop", "turn", "river")
        assertEquals(listOf("3 260"), wins())
        assertEquals(mapOf(2 to 0L, 3 to 300L), stacks())
    }

    @Test fun aRemovedBetAboveEveryLiveAllInGoesToTheDeepestPot() {
        val stacks = mutableMapOf(1 to 100L, 2 to 30L, 3 to 20L)
        val round = Betting(stacks, listOf(1, 2, 3), 1, 5, 10)
        assertTrue(round.move(1, "raise", 80))
        round.forfeit(1)
        assertTrue(round.move(2, "allin"))
        assertTrue(round.move(3, "call"))
        assertEquals(0, round.actor)
        round.pay(mapOf(2 to 1, 3 to 9))
        assertEquals(listOf(Payout(60, mapOf(3 to 60L)), Payout(70, mapOf(2 to 70L))), round.payouts)
    }

    @Test fun buttonMovesOnAfterTheDealerIsRemoved() {
        start(4)
        run("remove:1")
        assertEquals(4L, number("actor"))
        run("fold:4", "fold:2")
        assertEquals(listOf("3 10"), wins())
        run("end", "deal")
        assertEquals(listOf(2L, 3L, 4L), listOf("button", "smallBlind", "bigBlind").map(::number))
    }

    @Test fun removedBigBlindIsNotOwedByTheSmallBlind() {
        start(3)
        run("remove:3", "fold:1")
        assertEquals(listOf("2 15"), wins())
        assertEquals(mapOf(1 to 100L, 2 to 110L), stacks())
        run("end", "deal")
        assertEquals(listOf(2L, 2L, 1L), listOf("button", "smallBlind", "bigBlind").map(::number))
    }

    @Test fun foldedPlayerCanBeRemovedWithoutTouchingTheTurn() {
        start(3)
        run("fold:1", "remove:1")
        assertEquals(2L, number("actor"))
        assertEquals(15L, number("pot"))
    }

    @Test fun removalWorksAtSetupAndBetweenHands() {
        join("Dad")
        join("Mum")
        run("remove:1")
        assertEquals(mapOf(2 to 0L), stacks())
        join("Christopher1")
        run("setup:100:5:10", "deal", "fold:1", "end", "remove:2")
        assertEquals(mapOf(1 to 95L), stacks())
        assertFalse(table.act("remove:2", table.revision))
        assertFalse(table.act("remove:9", table.revision))
        run("remove:1")
        assertEquals(emptyMap<Int, Long>(), stacks())
        join("Dad")
        join("Mum")
        run("deal")
    }

    @Test fun staleConfirmationRemovesNobody() {
        val first = join("Dad")
        join("Mum")
        run("setup:100:5:10")
        val prompted = table.revision
        assertEquals(204, table.phone("leave", first, 0).status)
        join("Christopher1")
        assertFalse(table.act("remove:1", prompted))
        assertEquals(mapOf(1 to 100L, 2 to 100L), stacks())
        val beforeDeal = table.revision
        run("deal")
        assertFalse(table.act("remove:1", beforeDeal))
        assertEquals("betting", action())
    }

    @Test fun removedPhoneIsRefusedAndRejoinsAsSomeoneNew() {
        val (old, other) = start(3)
        run("remove:1")
        for (command in listOf("status", "peek", "show", "decline", "leave", "name")) {
            assertEquals(command, 410, table.phone(command, old, 1, 1, "Dad").status)
        }
        assertFalse(table.board().contains("Christopher1"))
        val again = table.phone("join", old)
        assertEquals(200, again.status)
        assertNotEquals(old, again.cookie!!)
        assertEquals("", status(again.cookie!!).getValue("name").jsonPrimitive.content)
        assertEquals(410, table.phone("status", old).status)
        assertEquals(409, table.phone("peek", again.cookie, 1).status)
        assertEquals("[\"QS\",\"QH\"]", table.phone("peek", other, 1).body)
    }

    @Test fun removedWinnerKeepsTheResultButANewcomerDoesNotInheritIt() {
        val (_, loser) = start(3)
        run("allin:1", "call:2", "call:3", "flop", "turn", "river", "show2")
        assertNotEquals("0", status(loser).getValue("request").toString())
        run("remove:2")
        assertEquals("0", status(join("Mum")).getValue("request").toString())
        run("remove:1")
        val newcomer = join("Mum")
        val winner = board().getValue("winners").jsonArray.single().jsonObject
        assertEquals("Christopher1", winner.getValue("name").jsonPrimitive.content)
        assertEquals("300", winner.getValue("amount").toString())
        val view = status(newcomer)
        assertEquals("0", view.getValue("request").toString())
        assertEquals("[]", view.getValue("winners").toString())
        val seat = board().getValue("seats").jsonArray.first().jsonObject
        for (flag in listOf("canShow", "pending", "playing")) assertEquals(flag, "false", seat.getValue(flag).toString())
        assertEquals("100", seat.getValue("stack").toString())
        run("end", "deal")
    }

    @Test fun recordRemovalForGodot() {
        val steps = mutableListOf<String>()
        fun play(command: String) {
            steps.add(command + "\t" + table.board())
            run(command)
        }
        start(4)
        run("raise:4:45")
        play("remove:4")
        play("remove:1")
        play("fold:2")
        play("remove:3")
        play("end")
        play("remove:2")
        steps.add("done\t" + table.board())
        File("../../build").mkdirs()
        File("../../build/board-remove.txt").writeText(steps.joinToString("\n"))
    }
}
