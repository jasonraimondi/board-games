package isle

import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.Callable
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

/** A phone as the table sees it: a cookie, and a new name for each tap. */
class Phone(var table: Table, var token: String? = null) {
    private var taps = 0

    fun say(command: String, tap: String = "$this ${++taps}"): Reply = table.phone(token, command, tap).also { reply -> reply.cookie?.let { token = it } }
    fun look(): JsonObject = Json.parseToJsonElement(table.phone(token).body).jsonObject
    fun sit(place: Int) = apply { assertEquals(200, say("sit:$place").status) }
    fun hand() = look().getValue("own").jsonObject.getValue("hand").toString()
}

class TableTest {
    private var now = 0L
    private var saved = ""
    private val table = Table(clock = { now }, save = { saved = it })
    private fun board(from: Table = table) = Json.parseToJsonElement(from.boardView()).jsonObject
    private fun JsonObject.has(key: String, value: String) = assertEquals(key, value, get(key).toString())

    /** Red, Blue and White with phones, and Purple with open cards. */
    private fun begin(): List<Phone> {
        val phones = (0..2).map { Phone(table).sit(it) }
        assertEquals(Result.DONE, table.act("sit:3"))
        assertEquals(Result.DONE, table.act("start"))
        return phones
    }

    @Test fun aVisitorChoosesAPlace() {
        val phone = Phone(table)
        phone.look().run { has("isSeated", "false"); has("asked", "null"); has("phones", "[]") }
        phone.sit(2)
        phone.look().run { has("isSeated", "true"); has("place", "2"); has("isPlaying", "false") }
        board().run { has("seated", "[2]"); has("phones", "[2]") }
        assertEquals(200, phone.say("leave").status)
        board().has("seated", "[]")
    }

    /** Runs all of these at the same moment. */
    private fun <T> together(vararg tasks: () -> T): List<T> {
        val start = CountDownLatch(1)
        val pool = Executors.newFixedThreadPool(tasks.size)
        val results = tasks.map { task -> pool.submit(Callable { start.await(); task() }) }
        start.countDown()
        return results.map { it.get() }.also { pool.shutdown() }
    }

    @Test fun aFullTable() {
        val phones = (0..3).map { Phone(table).sit(it) }
        val fifth = Phone(table)
        assertEquals(200, fifth.say("sit:0").status)
        fifth.look().run { has("isSeated", "false"); has("asked", "0") }
        board().has("claims", "[0]")
        phones[0].look().has("isSeated", "true")
        assertEquals(422, fifth.say("sit:4").status)
        assertEquals("somebody else asks first", 409, Phone(table).say("sit:0").status)
    }

    @Test fun twoPhonesWantOnePlace() {
        repeat(50) {
            val table = Table()
            val phones = List(2) { Phone(table) }
            together({ phones[0].say("sit:1") }, { phones[1].say("sit:1") })
            assertEquals(1, phones.count { it.look()["isSeated"].toString() == "true" })
        }
    }

    @Test fun aFreePlaceStaysFreeInAGame() {
        (0..2).forEach { Phone(table).sit(it) }
        table.act("start")
        assertEquals(422, Phone(table).say("sit:3").status)
    }

    @Test fun aRepeatedTapCountsOnce() {
        val phone = Phone(table)
        val first = phone.say("sit:0", "the same tap")
        val again = Phone(table)
        assertEquals("the answer got lost, so the phone has no cookie", first.cookie, again.say("sit:0", "the same tap").cookie)
        val phones = listOf(phone) + (1..2).map { Phone(table).sit(it) }
        table.act("start")
        table.game.phase = Phase.BUILD
        table.game.turn = 0
        table.game.hands[0] = listOf(8, 0, 0, 0, 0)
        table.game.ports = emptyMap()
        val trade = "trade:${table.game.step}:0:4"
        assertEquals(listOf(200, 200), List(2) { phones[0].say(trade, "one trade").status })
        assertEquals("[4,0,0,0,1]", phones[0].hand())
        assertEquals("a second tap for the same step is late", 409, phones[0].say(trade).status)
        assertEquals("[4,0,0,0,1]", phones[0].hand())
    }

    @Test fun phoneAndTableTapAtOnce() {
        val phones = begin()
        repeat(50) {
            table.game.phase = Phase.ROLL
            table.game.turn = 1
            table.game.step = ++table.game.lastId
            val command = "roll:${table.game.step}"
            val results = together({ phones[1].say(command).status }, { table.act("play:1:$command").status })
            assertEquals("the first tap counts", listOf(200, 409), results.sorted())
        }
    }

    @Test fun twoPlayersPutCardsBackAtOnce() {
        val phones = begin()
        repeat(50) { round ->
            table.game.run {
                phase = Phase.DISCARD
                seven = 1000 + round
                hands[0] = listOf(8, 0, 0, 0, 0)
                hands[1] = listOf(0, 9, 0, 0, 0)
                owed[0] = 4
                owed[1] = 4
            }
            val results = together({ phones[0].say("back:${1000 + round}:4,0,0,0,0").status }, { phones[1].say("back:${1000 + round}:0,4,0,0,0").status })
            assertEquals(listOf(200, 200), results)
            assertEquals(listOf(listOf(4, 0, 0, 0, 0), listOf(0, 5, 0, 0, 0), Phase.BANDIT), table.game.run { listOf(hands[0], hands[1], phase) })
        }
        assertEquals("an old seven", 409, phones[0].say("back:1000:4,0,0,0,0").status)
    }

    @Test fun twoPlayersAnswerAtOnce() {
        val phones = begin()
        repeat(50) {
            table.game.step = ++table.game.lastId
            table.game.run {
                phase = Phase.BUILD
                turn = 0
                hands[0] = listOf(3, 0, 0, 0, 0)
                hands[1] = listOf(0, 1, 0, 0, 0)
                hands[2] = listOf(0, 0, 2, 0, 0)
            }
            phones[0].say("offer:${table.game.step}:1,0,0,0,0:0,1,0,0,0")
            val offer = table.game.offer!!.id
            val results = together({ phones[1].say("yes:$offer").status }, { phones[2].say("counter:$offer:0,0,2,0,0:1,0,0,0,0").status },
                { table.act("play:3:no:$offer").status })
            assertEquals(listOf(200, 200, 200), results)
            val yes = table.game.offer!!.answers.single { it.player == 1 }.id
            val counter = table.game.offer!!.answers.single { it.player == 2 }.id
            assertEquals("only the player in turn chooses", 422, phones[1].say("choose:$yes").status)
            assertEquals("the table does not know what this counter-offer gives", Result.REFUSED, table.act("play:0:choose:$counter"))
            assertEquals(listOf(200, 409), together({ phones[0].say("choose:$yes", secret(12)).status }, { phones[0].say("choose:$counter", secret(12)).status }).sorted())
            assertEquals("one trade happened", 6, table.game.hands.sumOf { it.sum() })
            assertEquals("the offer is over", 409, phones[1].say("yes:$offer").status)
        }
    }

    @Test fun onlyThePhoneChoosesCards() {
        begin()
        table.game.run {
            phase = Phase.BUILD
            turn = 0
            hands[0] = listOf(8, 0, 0, 0, 0)
        }
        val step = table.game.step
        for (command in listOf("trade:$step:0:1", "offer:$step:1,0,0,0,0:0,1,0,0,0")) assertEquals(command, Result.REFUSED, table.act("play:0:$command"))
        table.game.run {
            phase = Phase.DISCARD
            owed[0] = 4
        }
        assertEquals(Result.REFUSED, table.act("play:0:back:${table.game.seven}:4,0,0,0,0"))
    }

    @Test fun afterARestart() {
        val phones = begin()
        table.game.hands[1] = listOf(1, 0, 3, 0, 0)
        table.act("keep out:0")
        phones[1].say("leave")
        val command = "outpost:${table.game.step}:${table.game.places(Kind.OUTPOST)[0]}"
        val token = "play:${table.game.turn}:$command"
        table.act(token).let { if (it != Result.DONE) phones[table.game.turn].say(command) }
        val next = Table(saved, clock = { now })
        assertEquals("the link stays the same", table.code, next.code)
        assertEquals(table.game.state(), next.game.state())
        board(next).run { has("phones", "[0,1,2]"); has("away", "[0,1,2]") }
        val back = Phone(next, phones[1].token)
        assertEquals("[1,0,3,0,0]", back.hand())
        board(next).has("away", "[0,2]")
        assertEquals("a tap from before the restart", 409, Phone(next, phones[table.game.turn.coerceAtMost(2)].token).say("roll:1").status)
    }

    /** After Board got another address the phone has no cookie, just like a new phone. */
    @Test fun aNewPhoneIsLetIn() {
        val phones = begin()
        table.game.hands[1] = listOf(0, 0, 0, 0, 2)
        val new = Phone(table)
        new.say("sit:1")
        new.look().run { has("isSeated", "false"); has("asked", "1"); assertFalse(containsKey("own")) }
        assertEquals("[0,0,0,0,2]", phones[1].hand())
        assertEquals(Result.DONE, table.act("keep out:1"))
        new.look().has("asked", "null")
        new.say("sit:1")
        assertEquals(Result.DONE, table.act("let in:1"))
        assertEquals("[0,0,0,0,2]", new.hand())
        phones[1].look().run { has("isSeated", "false"); assertFalse(containsKey("own")) }
        new.look()
        val gone = Phone(table)
        gone.say("sit:2")
        now += 5001
        board().has("claims", "[]")
        assertEquals("a phone that went away is not let in", Result.REFUSED, table.act("let in:2"))
    }

    @Test fun aPhoneThatIsAway() {
        val phones = begin()
        assertEquals("the phone is there", Result.REFUSED, table.act("without phone:1"))
        now += 5001
        phones[0].look()
        board().run { has("away", "[1,2]"); assertEquals("null", getValue("open").jsonArray[1].toString()) }
        assertEquals(Result.DONE, table.act("without phone:1"))
        board().run { has("phones", "[0,2]"); assertNotEquals("null", getValue("open").jsonArray[1].toString()) }
        phones[1].look().has("isSeated", "false")
        assertEquals("a player with open cards takes a phone in the game", 200, phones[1].say("sit:1").status)
        assertEquals(Result.DONE, table.act("let in:1"))
        board().has("phones", "[0,1,2]")
    }

    @Test fun aStolenCardStaysASecret() {
        begin()
        table.game.run {
            phase = Phase.STEAL
            turn = 3
            bandit = 0
            outposts[Island.tileCorners[0][0]] = 0
            hands[0] = listOf(0, 0, 0, 5, 0)
        }
        assertEquals(Result.DONE, table.act("play:3:steal:${table.game.step}:0"))
        val open = board().getValue("open").jsonArray[3].jsonObject
        open.run { has("hand", "[0,0,0,1,0]"); has("gained", "[0,0,0,0,0]"); assertFalse(containsKey("change")) }
    }

    @Test fun nonsense() {
        val phones = begin()
        for (command in listOf("", "roll", "path:x", "path:${table.game.step}:999", "outpost:${table.game.step}:-1", "steal:${table.game.step}:9",
            "trade:${table.game.step}:7:9", "offer:${table.game.step}:1,1:", "back:0:-1,1,0,0,0", "let in:1", "new", "\u0000")) {
            phones[1].say(command)
            table.act(command)
            table.act("play:1:$command")
        }
        assertEquals("nothing happened", listOf(Phase.OUTPOST, 0), listOf(table.game.phase, table.game.placed))
    }
}
