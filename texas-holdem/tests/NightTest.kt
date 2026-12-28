package family

import java.io.File
import java.util.Random
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

class NightTest {
    private var now = 0L
    private var top = "AS AH KS KH QS QH JS JH 2D 3C 6S 9C TD".split(" ")
    private val table = FamilyTable({ now }, Holdem { top + (deck() - top.toSet()) })
    private val runout = arrayOf("flop", "turn", "river")

    private fun join(name: String = ""): String {
        val token = table.phone("join", null).cookie!!
        table.phone("name", token, text = name)
        return token
    }
    private fun run(vararg commands: String) {
        for (command in commands) assertTrue(command, table.act(command, table.revision))
    }
    private fun refused(vararg commands: String) {
        for (command in commands) assertFalse(command, table.act(command, table.revision))
    }
    private fun board() = Json.parseToJsonElement(table.board()).jsonObject
    private fun night() = board().getValue("night").jsonObject
    private fun phone(token: String) = Json.parseToJsonElement(table.phone("status", token).body).jsonObject
    private fun text(key: String) = board().getValue(key).jsonPrimitive.content
    private fun clock() = "${text("small")}/${text("big")} then " +
        "${night().getValue("next").jsonArray.joinToString("/")} in ${night()["wait"]}"
    private fun asking() = night().getValue("asking").jsonArray.map { it.jsonPrimitive.int }
    private fun stacks() = board().getValue("seats").jsonArray.associate {
        it.jsonObject.getValue("number").jsonPrimitive.int to it.jsonObject.getValue("stack").jsonPrimitive.long
    }
    private fun ranking() = night().getValue("places").jsonArray.map {
        val place = it.jsonObject
        "${place["place"]}${if (place.getValue("tied").jsonPrimitive.boolean) "=" else ""} " +
            place.getValue("name").jsonPrimitive.content
    }
    private fun pass(minutes: Int) = repeat(minutes * 60) {
        now += 1000
        table.board()
    }
    private fun start(players: Int, setup: String = "setup:100:5:10:15"): List<String> {
        val tokens = listOf("Mum", "Dad", "Zoe", "Max", "Ann", "Bob").take(players).map(::join)
        run(setup)
        return tokens
    }

    @Test fun newBlindsWaitForTheNextHand() {
        start(2, "setup:1000:5:10:15")
        run("deal")
        pass(14)
        assertEquals("5/10 then 10/20 in 1", clock())
        pass(1)
        assertEquals("5/10 then 10/20 in 0", clock())
        run("call:1")
        assertEquals("20", text("pot"))
        run("fold:2", "end")
        assertEquals("10/20 then 15/30 in 15", clock())
        run("deal")
        assertEquals("30", text("pot"))
        assertEquals("true", night()["raised"].toString())
        run("fold:2", "end", "deal")
        assertEquals("false", night()["raised"].toString())
    }

    @Test fun aLongHandSkipsTheLevelsThatPassed() {
        start(2, "setup:1000:5:10:15")
        run("deal")
        pass(47)
        assertEquals("5/10 then 25/50 in 0", clock())
        run("fold:1", "end")
        assertEquals("25/50 then 40/80 in 13", clock())
        run("deal")
        assertEquals("75", text("pot"))
    }

    @Test fun blindsFollowTheScheduleUntilOneBigBlindIsEveryChip() {
        val seen = (0..16).map { level ->
            val table = FamilyTable({ now })
            repeat(2) { table.phone("join", null) }
            fun act(command: String) = assertTrue(command, table.act(command, table.revision))
            act("setup:1000:5:10:1")
            act("deal")
            repeat(level * 60) {
                now += 1000
                table.board()
            }
            act("fold:1")
            act("end")
            val view = Json.parseToJsonElement(table.board()).jsonObject
            "${view["small"]}/${view["big"]}"
        }
        assertEquals(("5/10 10/20 15/30 25/50 40/80 60/120 100/200 150/300 250/500 400/800 600/1200 1000/2000 " +
            "1500/3000 2500/5000 4000/8000 6000/12000 6000/12000").split(" "), seen)
    }

    @Test fun theClockRunsOnlyDuringAHandWhileBoardIsAwake() {
        val (phone) = start(2)
        pass(5)
        assertEquals("before the first deal", "5/10 then 10/20 in 15", clock())
        run("deal")
        pass(4)
        assertEquals("5/10 then 10/20 in 11", clock())
        now += 600 * 60_000L
        assertEquals("asleep or paused", "5/10 then 10/20 in 11", clock())
        repeat(300) {
            now += 1000
            table.phone("status", phone)
        }
        assertEquals("phones alone", "5/10 then 10/20 in 11", clock())
        run("fold:1", "end")
        pass(30)
        assertEquals("between hands", "5/10 then 10/20 in 11", clock())
        run("deal")
        pass(1)
        assertEquals("5/10 then 10/20 in 10", clock())
    }

    @Test fun oneRefillThenOutAndAHeadsUpFinish() {
        val (mum, dad, zoe) = start(3)
        run("deal", "allin:1", "call:2", "fold:3", *runout, "end")
        assertEquals(listOf(2), asking())
        assertEquals("true", phone(dad)["asking"].toString())
        refused("deal", "refill:1", "sitout:2")
        run("refill:2")
        assertEquals(mapOf(1 to 210L, 2 to 100L, 3 to 90L), stacks())
        refused("refill:2", "out:2")
        run("deal", "allin:2", "fold:3", "call:1", *runout)
        assertEquals(emptyList<Int>(), asking())
        assertEquals(listOf("3 Dad"), ranking())
        run("end")
        refused("refill:2")
        run("deal", "allin:1", "call:3", *runout)
        assertEquals("3", phone(dad)["place"].toString())
        assertEquals("false", phone(dad)["playing"].toString())
        run("end", "out:3")
        assertEquals("over", text("action"))
        assertEquals(listOf("1 Mum", "2 Zoe", "3 Dad"), ranking())
        assertEquals(listOf("1", "3", "2"), listOf(mum, dad, zoe).map { phone(it)["place"].toString() })
        assertEquals("true", phone(mum)["over"].toString())
        refused("deal", "refill:3", "stop")
    }

    @Test fun knockoutsInOneHandRankByTheChipsTheyStartedItWith() {
        val (_, dad) = start(3)
        run("deal", "fold:1", "fold:2", "end")
        assertEquals(mapOf(1 to 100L, 2 to 95L, 3 to 105L), stacks())
        top = "KS KH QS QH AS AH 2D 3C 6S 9C TD".split(" ")
        run("deal", "allin:2", "allin:3", "call:1", *runout, "end")
        assertEquals(listOf(1, 2), asking())
        run("out:2")
        assertEquals("no place while a choice can change it", listOf("0 Dad"), ranking())
        assertEquals("0", phone(dad)["place"].toString())
        run("out:1")
        assertEquals(listOf("1 Zoe", "2 Mum", "3 Dad"), ranking())
    }

    @Test fun equalKnockoutsShareThePlace() {
        start(4)
        run("deal", "allin:4", "allin:1", "call:2", "call:3", *runout, "end", "out:3", "refill:4", "out:2")
        assertEquals(listOf("3= Dad", "3= Zoe"), ranking())
        run("deal")
    }

    @Test fun stoppingEarlyRanksByChips() {
        start(4)
        refused("stop")
        run("deal")
        refused("stop")
        run("fold:4", "fold:1", "fold:2")
        refused("stop")
        run("end")
        assertEquals(mapOf(1 to 100L, 2 to 95L, 3 to 105L, 4 to 100L), stacks())
        run("stop")
        assertEquals("over", text("action"))
        assertEquals(listOf("1 Zoe", "2= Mum", "2= Max", "4 Dad"), ranking())
    }

    @Test fun stoppingEarlyKeepsTheOrderOfPlayersWithoutChips() {
        start(4)
        run("deal", "remove:4", "allin:1", "call:2", "fold:3", *runout, "end", "stop")
        assertEquals(listOf("1 Mum", "2 Zoe", "3 Dad", "4 Max"), ranking())
    }

    @Test fun removalAndLeavingCountFromThatMoment() {
        val tokens = start(5)
        run("deal", "remove:5", "allin:4", "allin:1", "fold:2", "fold:3", *runout, "end")
        assertEquals(listOf(4), asking())
        assertEquals("Ann goes before the player who lost the hand", listOf("5 Ann"), ranking())
        run("out:4")
        assertEquals(204, table.phone("leave", tokens[1], 2).status)
        assertEquals(listOf("3 Dad", "4 Max", "5 Ann"), ranking())
        run("remove:3")
        assertEquals("over", text("action"))
        assertEquals(listOf("1 Mum", "2 Zoe", "3 Dad", "4 Max", "5 Ann"), ranking())
        run("remove:1")
        assertEquals("1 Mum", ranking().first())
    }

    @Test fun nobodyJoinsOrReturnsWithFreshChips() {
        val (mum, dad, zoe) = start(3)
        val max = join("Max")
        run("deal", "remove:3")
        for (token in listOf(null, zoe)) assertEquals(423, table.phone("join", token).status)
        run("remove:4", "allin:1", "call:2", *runout, "end", "out:2")
        assertEquals("over", text("action"))
        val again = Json.parseToJsonElement(table.phone("join", dad).body).jsonObject
        assertEquals(listOf("true", "2"), listOf(again["out"], again["place"]).map { it.toString() })
        assertEquals(0L, stacks()[2])
        assertEquals(204, table.phone("leave", dad, 2).status)
        for (token in listOf(null, max)) assertEquals(423, table.phone("join", token).status)
        run("again")
        assertEquals(mapOf(1 to 100L), stacks())
        assertEquals("[]", night()["places"].toString())
        refused("deal")
        assertEquals(200, table.phone("join", null).status)
        run("deal")
        assertEquals("false", phone(mum)["out"].toString())
    }

    @Test fun aNewNightStartsOver() {
        start(2, "setup:100:5:10:1")
        run("deal", "allin:1", "call:2", *runout, "end", "refill:2", "deal")
        pass(3)
        run("fold:2", "end", "stop", "again")
        assertEquals(mapOf(1 to 100L, 2 to 100L), stacks())
        assertEquals("5/10 then 10/20 in 1", clock())
        run("deal", "allin:1", "call:2", *runout, "end", "refill:2")
    }

    @Test fun awayPlayersKeepPayingBlindsSoNobodyIsWaitedFor() {
        val (_, dad) = start(2)
        now += 60_000
        table.phone("status", dad)
        run("deal", "allin:1", "call:2", *runout, "end")
        now += 60_000
        run("refill:2", "deal")
        assertEquals("15", text("pot"))
    }

    @Test fun aPlayerWhoMustChooseCanLeaveOrBeRemoved() {
        val tokens = start(3)
        run("deal", "allin:1", "call:2", "call:3", *runout, "end")
        assertEquals(204, table.phone("leave", tokens[1], 2).status)
        assertEquals(listOf(3), asking())
        run("remove:3")
        assertEquals(listOf("1 Mum", "2= Dad", "2= Zoe"), ranking())
    }

    @Test fun theCasualTableIsUnchanged() {
        val tokens = start(2, "setup:100:5:10")
        assertNull(board()["night"])
        repeat(3) {
            tokens.forEach(::phone)
            run("deal")
            run("allin:${text("actor")}")
            pass(40)
            run("call:${text("actor")}", *runout, "end")
            assertEquals(listOf("5", "10"), listOf(text("small"), text("big")))
            refused("stop", "out:2", "again")
            run("refill:2")
        }
        assertEquals(mapOf(1 to 400L, 2 to 100L), stacks())
        tokens.forEach(::phone)
        run("deal")
        val late = join("Zoe")
        assertEquals(100L, stacks()[3])
        assertNull(phone(late)["night"])
    }

    @Test fun nightSettingsAreChecked() {
        join()
        refused("setup:100:5:10:0", "setup:100:5:10:121", "setup:100:5:10:x", "setup:100:5:10:15:1")
        run("setup:100:5:10:120")
    }

    private class Evening(val nights: Random, players: Int, val start: Long, minutes: Int) {
        var now = 0L
        val game = Holdem { deck().shuffled(nights) }
        val table = FamilyTable({ now }, game)
        val phones = (1..players).associateWith { table.phone("join", null).cookie!! }.toMutableMap()
        var bought = players * start
        var hands = 0

        init {
            run("setup:$start:5:10:$minutes")
        }

        fun run(command: String) {
            assertTrue(command, table.act(command, table.revision))
            assertEquals(command, bought, game.stacks.values.sum() + (game.betting?.pot ?: 0))
        }
        fun wait(seconds: Int) = repeat(seconds) {
            now += 1000
            table.board()
        }
        fun lose(seat: Int) {
            bought -= game.stacks.getValue(seat)
            if (game.idle && nights.nextBoolean()) assertEquals(204, table.phone("leave", phones[seat], game.hand).status)
            else run("remove:$seat")
            phones.remove(seat)
        }
        fun refill(seat: Int) {
            bought += start
            run("refill:$seat")
        }
        fun ranking() = game.night!!.places
    }

    @Test fun everyRandomNightEndsWithAllChipsCountedAndOnePlaceEach() {
        val nights = Random(12)
        repeat(1500) { index ->
            val players = 2 + index % 5
            val evening = Evening(nights, players, listOf(20L, 137L, 1000L)[index % 3], 1 + nights.nextInt(20))
            val game = evening.game
            while (game.action != "over") {
                assertTrue("night $index goes on", evening.hands < 5000)
                evening.wait(nights.nextInt(20))
                val round = game.betting
                val asking = game.night!!.asking
                when {
                    nights.nextInt(400) == 0 && game.night!!.started ->
                        evening.lose(evening.phones.keys.elementAt(nights.nextInt(evening.phones.size)))
                    asking.isNotEmpty() && game.idle -> asking.elementAt(nights.nextInt(asking.size)).let {
                        if (nights.nextInt(3) > 0) evening.refill(it) else evening.run("out:$it")
                    }
                    round != null && round.actor != 0 -> {
                        val choice = round.choices[nights.nextInt(round.choices.size)]
                        val sized = choice == "bet" || choice == "raise"
                        evening.run("$choice:${round.actor}" + if (sized) ":${round.minTo}" else "")
                    }
                    else -> {
                        if (game.action == "deal") evening.hands++
                        evening.run(game.action)
                    }
                }
            }
            val ranking = evening.ranking()
            assertEquals((1..players).toList(), ranking.map { it.seat }.sorted())
            assertEquals(1, ranking.count { it.place == 1 })
            for (entry in ranking) assertEquals(entry.place, 1 + ranking.count { it.place < entry.place })
        }
    }

    @Test fun aSixPlayerNightWithDefaultSettingsEndsInOneEvening() {
        val nights = Random(7)
        fun play(minutes: Int) = List(50) {
            val evening = Evening(nights, 6, 1000, minutes)
            val game = evening.game
            var pauses = 0
            while (game.action != "over") {
                val round = game.betting
                val asking = game.night!!.asking
                when {
                    round != null && round.actor != 0 -> {
                        evening.wait(10)
                        evening.run(sensible(game, nights))
                    }
                    asking.isNotEmpty() && game.idle -> evening.refill(asking.first())
                    game.action == "deal" -> {
                        pauses += 20
                        evening.hands++
                        evening.run("deal")
                        evening.wait(15)
                    }
                    else -> {
                        evening.wait(if (game.action == "end") 15 else 5)
                        evening.run(game.action)
                    }
                }
            }
            Triple((evening.now / 60_000 + pauses / 60).toInt(), evening.hands, game.blinds.big)
        }.sortedBy { it.first }
        for (minutes in listOf(15, 10)) {
            val evenings = play(minutes)
            println("Six players, 1000 chips, 5/10, $minutes minutes: " + listOf(5, 25, 45).joinToString(" | ") {
                evenings[it].run { "$first min, $second hands, big blind $third" }
            })
            assertTrue(evenings[45].first in 60..300)
        }
    }

    private fun sensible(game: Holdem, luck: Random): String {
        val round = game.betting!!
        val actor = round.actor
        val hole = game.peek(actor)
        val stack = game.stacks.getValue(actor)
        val ranks = hole.map { "23456789TJQKA".indexOf(it[0]) + 2 }
        val strength = if (game.community.isEmpty()) {
            if (ranks[0] == ranks[1]) 0.5 + ranks[0] / 28.0
            else (ranks.sum() - 5) / 32.0 + if (hole[0][1] == hole[1][1]) 0.06 else 0.0
        } else {
            val best = bestHand(hole + game.community)
            val pairedAlone = game.community.size - game.community.map { it[0] }.toSet().size
            val category = generateSequence(best.score) { it / 15 }.take(6).last() - pairedAlone
            if (category <= 0) ranks.max() / 40.0 else 0.45 + category * 0.17
        } + luck.nextDouble() * 0.2 - 0.1
        val price = round.call.toDouble() / (round.pot + round.call)
        val risk = round.call.toDouble() / stack
        val short = stack < 8 * game.blinds.big
        val raise = round.choices.find { it == "raise" || it == "bet" }
        return when {
            short && strength > 0.6 && "allin" in round.choices -> "allin:$actor"
            strength > 0.72 && raise != null ->
                "$raise:$actor:${(round.minTo + round.pot / 2).coerceIn(round.minTo, round.maxTo)}"
            round.call == 0L -> "check:$actor"
            strength > 0.25 + price * 0.6 + risk * 0.25 -> "call:$actor"
            else -> "fold:$actor"
        }
    }

    @Test fun recordNightForGodot() {
        val names = listOf("Grandpa J\u00f6hn", "Dad", "Maximilianna", "Christopher1", "", "\u0416\u0430\u0441\u043c\u0438\u043d")
        val tokens = names.map(::join)
        val steps = mutableListOf<String>()
        fun step(vararg commands: String) {
            for (command in commands) {
                tokens.forEach { table.phone("status", it) }
                steps.add(command + "\t" + table.board())
                run(command)
            }
        }
        step("setup:1000:5:10:15", "deal")
        pass(4)
        step("raise:4:45")
        pass(12)
        step("fold:5", "fold:6", "fold:1", "raise:2:200", "fold:3", "fold:4", "end", "deal")
        top = "QS QH AS AH KS KH JS JH TS TH 9S 9H 2D 3C 6S 7C 8D".split(" ")
        step("fold:5", "fold:6", "fold:1", "fold:2", "fold:3", "end", "deal",
            "allin:6", "fold:1", "call:2", "call:3", "fold:4", "fold:5", *runout, "end", "refill:3", "out:6", "deal")
        pass(20)
        step("allin:2", "call:3", "fold:4", "fold:5", "fold:1", *runout, "end", "deal", "fold:4", "fold:5", "fold:1", "end")
        table.phone("leave", tokens[4], text("hand").toInt())
        step("deal", "remove:4", "allin:1", "call:2", *runout, "end", "out:1", "again")
        steps.add("done\t" + table.board())
        File("../../build").mkdirs()
        File("../../build/board-night.txt").writeText(steps.joinToString("\n"))
    }

    @Test fun recordStoppedNightForGodot() {
        val steps = mutableListOf<String>()
        fun step(command: String) {
            steps.add(command + "\t" + table.board())
            run(command)
        }
        listOf("Mum", "Dad", "Maximilianna", "Max", "").forEach(::join)
        run("setup:1000:5:10:15", "deal", "fold:4", "fold:5", "fold:1", "fold:2", "end")
        step("stop")
        steps.add("done\t" + table.board())
        File("../../build").mkdirs()
        File("../../build/board-stop.txt").writeText(steps.joinToString("\n"))
    }
}
