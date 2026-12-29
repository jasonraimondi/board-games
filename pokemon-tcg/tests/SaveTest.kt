package pokemon

import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.Random
import java.util.concurrent.CompletableFuture
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SaveTest {
    @get:Rule val folder = TemporaryFolder()
    private val file by lazy { File(folder.root, "match.json") }
    private val draft by lazy { File(folder.root, "match.json.tmp") }
    private val port = freePort()
    private lateinit var server: TableServer
    private var newMatch: (Save?) -> Match = { Match(BOOK, saved = it) }

    private fun launch() {
        server = TableServer("127.0.0.1", "hand", BOOK, port, saveFile = SaveFile(file), newMatch = newMatch)
        server.start()
    }

    private fun restart(whileClosed: () -> Unit = {}) {
        server.stop()
        whileClosed()
        launch()
    }

    private fun hosting(test: () -> Unit) {
        launch()
        try { test() } finally { server.stop() }
    }

    private fun post(action: String, cookie: String?, text: String = "", url: String = server.url): HttpURLConnection {
        val connection = URL(url + action).openConnection() as HttpURLConnection
        connection.requestMethod = "POST"
        connection.setRequestProperty("Origin", url.substringBefore("/table"))
        if (cookie != null) connection.setRequestProperty("Cookie", cookie)
        connection.doOutput = true
        connection.outputStream.use { it.write(text.toByteArray()) }
        return connection
    }

    private fun status(action: String, cookie: String?, text: String = "") = post(action, cookie, text).responseCode
    private fun join() = post("join", null).getHeaderField("Set-Cookie").substringBefore(';')
    private fun chooseDecks(vararg cookies: String) {
        for (cookie in cookies) phone(cookie).player.let { assertEquals(200, status("deck", cookie, "$it ${FIRST_DECKS[it]}")) }
    }
    private fun body(cookie: String) = post("status", cookie).inputStream.reader().readText()
    private fun phone(cookie: String) = json.decodeFromString<PhoneView>(body(cookie))
    private fun board() = json.decodeFromString<BoardView>(server.board())
    private fun saved() = json.decodeFromString<Save>(file.readText())
    private fun edit(change: (Save) -> Save) = file.writeText(json.encodeToString(change(saved())))

    private fun rehearse(vararg names: String) {
        val states = names.map { name -> MOMENTS.first { it.name == name }.state!! }
        newMatch = { Match(BOOK, newGame = { _, _ -> Rehearsal(states) }, saved = it) }
    }

    private fun Save.withSeed(seed: Long, decks: List<String> = pairing(seed)) = copy(decks = decks, seats = seats.map { it.copy(accepted = null) }, game = SavedGame(seed, emptyList(),
        Game(decks.map(BOOK::deck), Dice(seed)).state.fingerprint()))

    private class Move(val player: Int, val text: String, val onPhone: Boolean)

    /** Any legal answer, read only from what Board and the phones are told. */
    private fun choose(board: BoardView, phones: List<PhoneView>, random: Random): Move {
        val ask = board.asks[random.nextInt(board.asks.size)]
        val keys = phones[ask.player].ask!!.options.map { it.key }
        val onBoard = ask.options.map { it.key }
        if (ask.kind != Kind.Find) assertTrue(keys.containsAll(onBoard))
        val busy = keys.filter { key -> listOf("end", "retreat", "swap").none(key::startsWith) }
        val most = minOf(ask.max, keys.size)
        val keyOnBoard = keys.filter { ask.kind == Kind.Find || it in onBoard }.zip(onBoard).toMap()
        val picks = when {
            ask.kind == Kind.Menu -> listOf(evenly(busy.ifEmpty { keys }, random).random(random))
            else -> keys.shuffled(random).take(ask.min + random.nextInt(most - ask.min + 1))
        }
        val onPhone = picks.isEmpty() || !keyOnBoard.keys.containsAll(picks) || random.nextBoolean()
        return Move(ask.player, (listOf("${ask.id}") + if (onPhone) picks else picks.map(keyOnBoard::getValue)).joinToString(" "), onPhone)
    }

    private fun List<String>.random(random: Random) = get(random.nextInt(size))

    @Test fun aRestartAfterEveryAnswerChangesNothing() = hosting {
        val phones = List(2) { join() }
        assertEquals(200, status("name", phones[0], "Ash"))
        chooseDecks(*phones.toTypedArray())
        assertTrue(server.act("swap-sides"))
        assertTrue(server.act("start"))
        val url = server.url
        fun bySide() = phones.sortedBy { phone(it).player }

        fun snapshot() = bySide().let { sides -> sides.map(::body) + server.board() }
        fun restartAndCompare(): List<String> {
            val before = snapshot()
            restart()
            assertEquals(url, server.url)
            assertEquals(before, snapshot())
            val save = saved()
            for (secret in save.seats.map { it.token } + "${save.game!!.seed}") assertFalse(before.any { secret in it })
            return before
        }

        fun playToTheEnd(seed: Long, decks: List<String>, restartedAt: MutableSet<Kind>): Int {
            restart { edit { it.withSeed(seed, decks) } }
            assertNull(board().notice)
            val random = Random(seed)
            var answers = 0
            var views = restartAndCompare()
            while (board().table!!.result == null) {
                assertTrue("no result after $answers answers", answers++ < 2000)
                board().asks.mapTo(restartedAt) { it.kind }
                val move = choose(json.decodeFromString(views[2]), views.take(2).map { json.decodeFromString(it) }, random)
                val step = board().step
                val sender = bySide()[move.player]
                if (move.onPhone) assertEquals(move.text, 200, status("answer", sender, move.text))
                else assertTrue(move.text, server.act("answer ${move.text}"))
                views = restartAndCompare()
                assertEquals(step + 1, board().step)
                if (move.onPhone) {
                    assertEquals("resend of ${move.text}", 200, status("answer", sender, move.text))
                    assertEquals(step + 1, board().step)
                }
            }
            return answers
        }

        val restartedAt = mutableSetOf<Kind>()
        val answers = mutableListOf<Int>()
        while (restartedAt.size < Kind.values().size) {
            assertTrue("never asked: ${Kind.values().toSet() - restartedAt}", answers.size < PAIRINGS)
            // Lure, the rarest question, comes only from Brushfire.
            answers += playToTheEnd(7_312_045_986_113 + 7 * answers.size, listOf("Brushfire", DECKS[answers.size % DECKS.size]), restartedAt)
        }
        println("Restarted after each answer of matches with $answers answers")

        val finished = saved().game!!
        assertEquals(200, status("rematch", phones[0]))
        restartAndCompare()
        assertNull(board().table!!.result)
        assertNotEquals(finished.seed, saved().game!!.seed)
        assertEquals(409, status("rematch", phones[1]))

        assertTrue(server.act("close"))
        val closed = server.url
        assertNotEquals(url, closed)
        restart()
        assertEquals(closed, server.url)
        assertEquals(404, post("status", phones[0], url = url).responseCode)
        assertEquals(listOf(false, false), board().players.map { it.joined })
        assertNull(board().table)
        assertNull(board().notice)
    }

    @Test fun theComputerMakesNoMoveUnderBoardsMenu() = hosting {
        chooseDecks(join())
        assertTrue(server.act("computer 1") && server.act("start"))
        fun waitFor(what: String, happened: () -> Boolean) {
            val deadline = System.currentTimeMillis() + 10_000
            while (!happened()) {
                assertTrue(what, System.currentTimeMillis() < deadline)
                Thread.sleep(1)
            }
        }
        val before = server.board()
        server.menuOpen = true
        assertTrue(server.act("think"))
        waitFor("the thought did not end") { server.act("think") }
        assertEquals(before, server.board())
        server.menuOpen = false
        waitFor("the computer did not go on") {
            server.act("think")
            server.board() != before
        }
    }

    @Test fun aMatchAgainstTheComputerGoesOnAfterEveryRestartAndRematch() = hosting {
        val phone = join()
        chooseDecks(phone)
        assertTrue(server.act("computer 1"))
        assertEquals(200, status("deck", phone, "1 Overgrowth"))
        assertTrue(server.act("start"))
        val random = Random(5)
        var answers = 0
        fun playToTheEnd() {
            while (board().table!!.result == null) {
                assertTrue("no result", answers++ < 2000)
                val before = body(phone) to server.board()
                if (answers % 5 == 0) {
                    restart()
                    assertEquals(before, body(phone) to server.board())
                }
                val step = board().step
                val ask = phone(phone).ask
                if (ask != null) {
                    val keys = ask.options.map { it.key }.shuffled(random).take(ask.max)
                    assertEquals(200, status("answer", phone, (listOf("${ask.id}") + keys).joinToString(" ")))
                } else {
                    assertTrue(server.act("think"))
                    val deadline = System.currentTimeMillis() + 10_000
                    while (board().step == step) {
                        assertTrue("the computer did not answer", System.currentTimeMillis() < deadline)
                        Thread.sleep(1)
                    }
                    assertEquals(1, saved().game!!.answers.last().player)
                }
            }
        }
        playToTheEnd()
        assertFalse(server.act("think"))
        assertEquals(200, status("rematch", phone))
        assertEquals(List(2) { "Overgrowth" }, saved().decks)
        playToTheEnd()

        val url = server.url
        assertEquals(200, status("change-decks", phone))
        restart()
        assertNull(saved().game)
        assertNull(board().table)
        assertNull(board().notice)
        assertEquals(url, server.url)
        assertEquals(listOf("" to false, "Computer" to true), board().players.map { it.name to it.chosen })
        assertEquals(null to "Overgrowth", phone(phone).let { it.deck to it.computerDeck })
        val second = join()
        assertEquals(listOf(0, 1), listOf(phone, second).map { phone(it).player })
        assertNull(saved().computer)
        assertEquals(listOf(false, false), board().players.map { it.chosen })
        assertEquals(listOf(null, null), listOf(phone, second).map { phone(it).deck })
        chooseDecks(phone)
        assertEquals(200, status("deck", second, "1 Blackout"))
        assertEquals(200, status("start", phone))
        val hands = listOf(phone, second).map { phone(it).hand }
        restart()
        assertEquals(hands, listOf(phone, second).map { phone(it).hand })
        assertTrue(hands[1].all { card -> BOOK.deck("Blackout").any { it.number == card.card } })
    }

    @Test fun aSaveFromBeforeTheComputerStillOpens() = hosting {
        val phones = List(2) { join() }
        chooseDecks(*phones.toTypedArray())
        assertTrue(server.act("start"))
        val hand = phone(phones[0]).hand
        restart { file.writeText(file.readText().replace(",\"computer\":null", "").also { assertFalse("computer" in it) }) }
        assertNull(board().notice)
        assertEquals(hand, phone(phones[0]).hand)
    }

    @Test fun aMatchSavedBeforeDecksWereSecretGoesOnAndItsLobbyForgetsThem() = hosting {
        val phones = List(2) { join() }
        chooseDecks(*phones.toTypedArray())
        val old = Regex(",\"choices\":\\[[^]]*]")
        fun age() = file.writeText(file.readText().also { assertTrue(old.containsMatchIn(it)) }.replace(old, ""))
        restart {
            age()
            file.writeText(file.readText().replace("\"decks\":[]", "\"decks\":[\"Zap!\",\"Blackout\"]").also { assertTrue("Zap!" in it) })
        }
        assertEquals(listOf(false, false), board().players.map { it.chosen })
        assertFalse(server.act("start"))
        chooseDecks(*phones.toTypedArray())
        assertTrue(server.act("start"))
        val hands = phones.map { phone(it).hand }
        restart(::age)
        assertNull(board().notice)
        assertEquals(hands, phones.map { phone(it).hand })
    }

    @Test fun manySavedMatchesReplayToTheSameViews() {
        for (seed in 0 until 60L) {
            var match = Match(BOOK, { 0L })
            val tokens = List(2) { match.phone("join", null).cookie!! }
            match = Match(BOOK, { 0L }, saved = match.save().withSeed(seed))
            fun views(): List<String> {
                tokens.forEach { match.phone("status", it) }
                return tokens.map { match.phone("status", it).body } + match.board()
            }
            val random = Random(seed)
            var answers = 0
            while (true) {
                val before = views()
                val save = json.encodeToString(match.save())
                match = Match(BOOK, { 0L }, saved = json.decodeFromString(save))
                assertEquals("match $seed, answer $answers", before, views())
                val board = json.decodeFromString<BoardView>(before[2])
                if (board.table!!.result != null) break
                assertTrue("match $seed has no result", answers++ < 2000)
                val move = choose(board, before.take(2).map { json.decodeFromString(it) }, random)
                if (move.onPhone) assertEquals(200, match.phone("answer", tokens[move.player], move.text).status)
                else assertTrue(match.act("answer ${move.text}"))
            }
        }
    }

    @Test fun anAnswerIsInTheFileBeforeItsReply() {
        rehearse("knockout", "result")
        hosting {
            val (near, far) = List(2) { join() }
            chooseDecks(near, far)
            server.act("start")
            assertEquals(200, status("answer", far, "35 prize:2"))
            assertEquals(listOf(Answer(35, 1, listOf("prize:2"))), saved().game!!.answers)
            assertTrue(server.act("answer 36 pokemon:3"))
            assertEquals(Answer(36, 0, listOf("pokemon:3")), saved().game!!.answers.last())
            assertEquals(200, status("name", near, "Ash"))
            assertEquals(listOf("Ash", ""), saved().names)
        }
    }

    @Test fun aCrashBeforeTheRenameLosesOnlyTheUnconfirmedAnswer() {
        rehearse("knockout", "result")
        hosting {
            val (near, far) = List(2) { join() }
            chooseDecks(near, far)
            server.act("start")
            assertEquals(200, status("answer", near, "36 pokemon:3"))
            val before = file.readBytes()
            assertEquals(200, status("answer", far, "35 prize:2"))
            for (written in listOf(file.readBytes(), file.readBytes().take(40).toByteArray())) {
                restart {
                    draft.writeBytes(written)
                    file.writeBytes(before)
                }
                assertNull(board().notice)
                assertEquals(listOf(35), board().asks.map { it.id })
                assertEquals(200, status("answer", near, "36 pokemon:3"))
                assertEquals(listOf(35), board().asks.map { it.id })
                assertEquals(200, status("answer", far, "35 prize:2"))
                assertNotNull(board().table!!.result)
            }
        }
    }

    @Test fun aFailedWriteKeepsTheOldSaveAndTheMatchGoesOn() {
        rehearse("knockout", "result")
        hosting {
            val (near, far) = List(2) { join() }
            chooseDecks(near, far)
            server.act("start")
            val before = file.readText()
            draft.mkdir()
            assertEquals(200, status("answer", near, "36 pokemon:3"))
            assertEquals(before, file.readText())
            assertEquals(Notice.Unsaved, board().notice)
            draft.delete()
            assertEquals(200, status("status", far))
            assertNull(board().notice)
            restart()
            assertEquals(listOf(35), board().asks.map { it.id })
        }
    }

    @Test fun twoPhonesAnsweringAroundARestartBothCountOnce() {
        rehearse("knockout", "result")
        hosting {
            val (near, far) = List(2) { join() }
            chooseDecks(near, far)
            server.act("start")
            repeat(8) { round ->
                val step = board().step
                fun answerUntilHeard(cookie: String, text: String) = CompletableFuture.supplyAsync {
                    val deadline = System.currentTimeMillis() + 10_000
                    var reply = 0
                    while (reply == 0 && System.currentTimeMillis() < deadline) {
                        reply = runCatching { status("answer", cookie, text) }.getOrDefault(0)
                        if (reply == 0) Thread.sleep(10)
                    }
                    reply
                }
                val early = answerUntilHeard(near, "36 pokemon:3")
                if (round % 2 == 0) early.join()
                server.stop()
                val late = answerUntilHeard(far, "35 prize:2")
                launch()
                assertEquals(listOf(200, 200), listOf(early, late).map { it.join() })
                assertEquals(2, saved().game!!.answers.size)
                assertNotNull(board().table!!.result)
                assertEquals(200, status("rematch", near))
                assertEquals(step, board().step)
            }
        }
    }

    @Test fun aReleasedPhoneStaysOutAndANewOneTakesItsSideAfterARestart() {
        hosting {
            val (near, far) = List(2) { join() }
            status("name", far, "Misty")
            chooseDecks(near, far)
            server.act("start")
            val hand = phone(far).hand
            restart()
            assertEquals(listOf(true, true), board().players.map { it.joined })
            assertEquals(listOf(false, false), board().players.map { it.present })
            assertEquals(409, status("join", null))
            assertTrue(server.act("release 1"))
            restart()
            assertEquals(410, status("status", far))
            val replacement = join()
            restart()
            assertEquals(listOf(410, 410), listOf("status", "join").map { status(it, far) })
            val view = phone(replacement)
            assertEquals(1 to hand, view.player to view.hand)
            assertEquals("Misty", view.players[1].name)
            assertEquals(0, phone(near).player)
        }
    }

    private fun assertLobbyWithBothPhones(notice: Notice, url: String, phones: List<String>) {
        assertEquals(notice, board().notice)
        assertEquals(url, server.url)
        assertNull(board().table)
        assertEquals(listOf("Ash", "Misty"), board().players.map { it.name })
        assertEquals(listOf(0, 1), phones.map { phone(it).player })
        assertTrue(server.act("start"))
        assertNull(board().notice)
        assertEquals(2, board().table!!.sides.size)
    }

    @Test fun aMatchThatCannotBeReplayedLeavesTheTableAndItsPhones() = hosting {
        val phones = List(2) { join() }
        phones.zip(listOf("Ash", "Misty")).forEach { (cookie, name) -> status("name", cookie, name) }
        chooseDecks(*phones.toTypedArray())
        server.act("start")
        val url = server.url
        val spoilt = listOf<Pair<Notice, (SavedGame) -> SavedGame>>(
            Notice.Damaged to { it.copy(answers = listOf(Answer(99, 0, listOf("end")))) },
            Notice.Damaged to { it.copy(check = it.check + 1) },
            Notice.Damaged to { it.copy(seed = it.seed + 1) }
        )
        restart { edit { it.copy(version = ENGINE_VERSION - 1) } }
        assertLobbyWithBothPhones(Notice.OtherVersion, url, phones)
        for ((notice, spoil) in spoilt) {
            restart { edit { it.copy(game = spoil(it.game!!)) } }
            assertLobbyWithBothPhones(notice, url, phones)
        }
        restart()
        assertNotNull(board().table)
    }

    @Test fun anotherVersionInTheLobbyIsNoNews() = hosting {
        join()
        restart { edit { it.copy(version = ENGINE_VERSION - 1) } }
        assertNull(board().notice)
        assertEquals(listOf(true, false), board().players.map { it.joined })
    }

    @Test fun anUnreadableSaveOpensANewTable() = hosting {
        for (spoil in listOf<(ByteArray) -> ByteArray>({ byteArrayOf() }, { it.copyOf(it.size / 2) }, { ByteArray(it.size) })) {
            val phone = join()
            val url = server.url
            restart { file.writeBytes(spoil(file.readBytes())) }
            assertEquals(Notice.Damaged, board().notice)
            assertNotEquals(url, server.url)
            assertEquals(404, post("status", phone, url = url).responseCode)
            assertEquals(listOf(false, false), board().players.map { it.joined })
            chooseDecks(*Array(2) { join() })
            assertTrue(server.act("start"))
            assertNull(board().notice)
            assertTrue(server.act("close"))
        }
    }
}
