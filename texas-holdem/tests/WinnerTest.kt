package family

import java.io.File
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

class WinnerTest {
    private class Play(cards: String, vararg names: String, start: Int = 1000) {
        private val top = cards.split(" ")
        val table = FamilyTable({ 0 }, Holdem { top + (deck() - top.toSet()) })
        val phones = names.map { name ->
            table.phone("join", null).cookie!!.also { table.phone("name", it, text = name) }
        }

        init { run("setup:$start:5:10", "deal") }

        fun run(vararg commands: String) = apply {
            for (command in commands) assertTrue(command, table.act(command, table.revision))
        }
        fun board() = wins(table.board())
        fun phone(seat: Int) = wins(table.phone("status", phones[seat - 1]).body)
        fun shown() = Json.parseToJsonElement(table.board()).jsonObject.getValue("seats").jsonArray
            .associate { it.jsonObject.getValue("number").jsonPrimitive.int to words(it.jsonObject.getValue("shown")) }
            .filterValues { it.isNotEmpty() }
        fun hands() = Json.parseToJsonElement(table.board()).jsonObject.getValue("winners").jsonArray.map {
            "${it.jsonObject.getValue("seat")} ${it.jsonObject.getValue("hand").jsonPrimitive.content}: " +
                words(it.jsonObject.getValue("best"))
        }
        private fun words(cards: JsonElement) = cards.jsonArray.joinToString(" ") { it.jsonPrimitive.content }
        private fun wins(body: String) = Json.parseToJsonElement(body).jsonObject.getValue("winners").jsonArray.map {
            val win = it.jsonObject
            val pot = if (win.getValue("main").jsonPrimitive.boolean) "main" else "side"
            "${win.getValue("seat")} ${win.getValue("name").jsonPrimitive.content} ${win.getValue("amount")} $pot"
        }
    }

    private val runout = arrayOf("flop", "turn", "river")
    private val unequal = arrayOf("raise:1:30", "fold:2", "call:3", "flop", "bet:3:50", "fold:1", "end", "deal",
        "allin:2", "call:3", "call:1")

    private fun showdown() = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Dad")
        .run("allin:1", "fold:2", "call:3", *runout)
    private fun fold() = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Mum", "Dad", "Maximilianna", start = 100)
        .run("raise:1:30", "fold:2", "call:3", "flop", "bet:3:50", "fold:1")
    private fun preflopFold() = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Maximilianna")
        .run("raise:1:30", "fold:2", "fold:3")
    private fun split() = Play("KS 4H QS QH KD 4C KH 9C 8D 5S 5D", "Christopher1", "Dad", "Maximilianna")
        .run("allin:1", "fold:2", "call:3", *runout)
    private fun sixWaySplit() = Play("2C 3H 4C 5H 6C 7H 2D 3D 4D 5D 6D 7D AS KS QS JS TS",
        "Christopher1", "Grandpa J\u00f6hn", "Dad", "Maximilianna", "", "\u0416\u0430\u0441\u043c\u0438\u043d")
        .run("allin:4", "call:5", "call:6", "call:1", "call:2", "call:3", *runout)
    private fun sidePots() = Play("AS AH QS QH KS KH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Maximilianna", start = 100)
        .run(*unequal, *runout)
    private fun severalPots() = Play("KS KH QS QH AS AH 2D 3C 6S 9C TD", "Mum", "Dad", "Maximilianna", start = 100)
        .run(*unequal, *runout)

    @Test fun showdownTurnsOverOnlyTheWinner() {
        assertEquals(mapOf(1 to "AS AH"), showdown().shown())
        assertEquals(listOf("1 Pair of Aces: AS AH 6S 9C TD"), showdown().hands())
    }

    @Test fun foldWinTurnsOverTheWinnerAndNamesNothingBeforeTheFlop() {
        assertEquals(mapOf(1 to "AS AH"), preflopFold().shown())
        assertEquals(listOf("1 : "), preflopFold().hands())
        assertEquals(mapOf(3 to "QS QH"), fold().shown())
        assertEquals(listOf("3 Pair of Queens: QS QH 2D 3C 6S"), fold().hands())
    }

    @Test fun splitAndSidePotsTurnOverEveryWinnerWithTheirOwnFive() {
        assertEquals(mapOf(1 to "KS 4H", 3 to "KD 4C"), split().shown())
        assertEquals(listOf("3 Two pair, Kings and Fives: KD KH 9C 5S 5D",
            "1 Two pair, Kings and Fives: KS KH 9C 5S 5D"), split().hands())
        assertEquals(mapOf(1 to "AS AH", 3 to "KS KH"), sidePots().shown())
        assertEquals(listOf("1 Pair of Aces: AS AH 6S 9C TD", "3 Pair of Kings: KS KH 6S 9C TD"), sidePots().hands())
    }

    @Test fun nothingIsTurnedOverBeforeTheHandEnds() {
        val play = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Maximilianna")
        for (command in listOf("allin:1", "fold:2", "call:3", "flop", "turn")) {
            play.run(command)
            assertEquals(command, emptyMap<Int, String>(), play.shown())
            for (card in listOf("AS", "AH", "KS", "KH", "QS", "QH"))
                assertFalse("$command $card", play.table.board().contains("\"$card\""))
        }
    }

    @Test fun losersStillDecideOnTheirOwnPhoneAndWinnersAreNotAsked() {
        val play = showdown()
        assertFalse(play.table.act("show1", play.table.revision))
        assertFalse(play.table.act("show2", play.table.revision))
        play.run("show3")
        for (card in listOf("KS", "KH", "QS", "QH")) assertFalse(card, play.table.board().contains("\"$card\""))
        val asked = Json.parseToJsonElement(play.table.phone("status", play.phones[2]).body).jsonObject
        val request = asked.getValue("request").jsonPrimitive.int
        assertEquals(409, play.table.phone("show", play.phones[0], 1, request).status)
        assertEquals(200, play.table.phone("show", play.phones[2], 1, request).status)
        assertEquals(mapOf(1 to "AS AH", 3 to "QS QH"), play.shown())
        assertEquals("true", Json.parseToJsonElement(play.table.phone("status", play.phones[0]).body)
            .jsonObject.getValue("shown").toString())
    }

    @Test fun aPlayerRemovedDuringTheHandIsNeverTurnedOver() {
        val play = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Maximilianna")
            .run("allin:1", "call:2", "call:3", "remove:1", *runout)
        assertEquals(mapOf(2 to "KS KH"), play.shown())
        assertFalse(play.table.board().contains("\"AS\""))
    }

    @Test fun showdownNamesOneWinner() =
        assertEquals(listOf("1 Christopher1 2005 main"), showdown().board())

    @Test fun returnedBetIsNotPartOfAWinByFold() =
        assertEquals(listOf("3 Maximilianna 65 main"), fold().board())

    @Test fun splitPotNamesEveryWinnerWithTheirShare() {
        assertEquals(listOf("3 Maximilianna 1003 main", "1 Christopher1 1002 main"), split().board())
        assertEquals(listOf("2 Grandpa J\u00f6hn 1000 main", "3 Dad 1000 main", "4 Maximilianna 1000 main",
            "5  1000 main", "6 \u0416\u0430\u0441\u043c\u0438\u043d 1000 main", "1 Christopher1 1000 main"),
            sixWaySplit().board())
    }

    @Test fun sidePotWinnerFollowsTheMainPotWinner() =
        assertEquals(listOf("1 Christopher1 210 main", "3 Maximilianna 50 side"), sidePots().board())

    @Test fun severalPotsBecomeOneTotal() =
        assertEquals(listOf("3 Maximilianna 260 main"), severalPots().board())

    @Test fun phonesInTheHandHearWhoWonUntilEndHand() {
        val play = Play("AS AH KS KH QS QH 2D 3C 6S 9C TD", "Christopher1", "Dad", "Maximilianna")
        val late = play.table.phone("join", null).cookie!!
        play.run("allin:1", "fold:2", "call:3", "flop", "turn")
        assertEquals(emptyList<String>(), play.phone(1))
        play.run("river")
        for (seat in 1..3) assertEquals(listOf("1 Christopher1 2005 main"), play.phone(seat))
        assertFalse(play.table.phone("status", late).body.contains("Christopher1"))
        for (phone in play.phones) {
            val body = play.table.phone("status", phone).body
            for (card in listOf("AS", "AH", "KS", "KH", "QS", "QH")) assertFalse(body.contains("\"$card\""))
        }
        play.run("end")
        assertEquals(emptyList<String>(), play.board())
        assertEquals(emptyList<String>(), play.phone(1))
    }

    @Test fun recordResultsForGodot() {
        val results = mapOf("showdown" to showdown(), "fold" to fold(), "preflop-fold" to preflopFold(), "split" to split(),
            "six-way" to sixWaySplit(), "side-pots" to sidePots(), "several-pots" to severalPots())
        File("../../build").mkdirs()
        File("../../build/board-wins.txt")
            .writeText(results.map { (name, play) -> name + "\t" + play.table.board() }.joinToString("\n"))
    }
}
