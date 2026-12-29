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

    @Test fun boardSwapsSidesAndStartsOnlyWhenBothHaveChosen() {
        val a = join()
        assertFalse(match.act("start"))
        val b = join()
        rename(a, "Ash")
        assertTrue(match.act("swap-sides"))
        assertEquals(listOf("", "Ash"), names())
        assertEquals(1, view(a).player)
        for (command in listOf("deck 0 Brushfire", "deck 1 Overgrowth")) assertFalse(command, match.act(command))
        assertFalse(match.act("start"))
        match.chooseDecks(a)
        assertEquals(listOf(false, true), board().players.map { it.chosen })
        assertFalse(match.act("start"))
        match.chooseDecks(b)
        assertFalse(match.act("dance"))
        assertTrue(match.act("start"))
        assertFalse(match.act("swap-sides"))
        assertEquals(409, ask(a, "deck", "1 Overgrowth"))
        val hands = listOf(a, b).map { view(it).hand }
        assertEquals(listOf(7, 7), hands.map { it.size })
        assertTrue(hands[0].map { it.card }.all { number -> BOOK.deck("Brushfire").any { it.number == number } })
        assertTrue(hands[1].map { it.card }.all { number -> BOOK.deck("Overgrowth").any { it.number == number } })
    }

    private fun ask(token: String, action: String, text: String = "") = match.phone(action, token, text).status

    @Test fun aPhoneChoosesTheComputerBothDecksAndStarts() {
        val a = join()
        assertEquals(409, ask(a, "start"))
        assertEquals(422, ask(a, "deck", "1 Overgrowth"))
        assertEquals(409, ask(a, "computer", "0"))
        assertEquals(200, ask(a, "computer", "1"))
        assertEquals(PlayerView("Computer", chosen = true, joined = true, present = true), board().players[1])
        assertEquals(200, ask(a, "deck", "1 Overgrowth"))
        assertEquals("Overgrowth", view(a).computerDeck)
        for (bad in listOf("1 Nothing", "0 Nothing", "0", "0 ", "2 Overgrowth", "Overgrowth", "")) assertEquals(bad, 422, ask(a, "deck", bad))
        assertEquals(409, ask(a, "start"))
        assertEquals(200, ask(a, "deck", "0 Brushfire"))
        assertEquals(200, ask(a, "swap-sides"))
        assertEquals(1, view(a).player)
        assertEquals(listOf("Computer", ""), names())
        assertEquals("Brushfire" to "Overgrowth", view(a).let { it.deck to it.computerDeck })
        assertEquals(200, ask(a, "start"))
        assertEquals(listOf("Overgrowth", "Brushfire"), match.save().decks)
        assertEquals(409, ask(a, "computer"))
        assertEquals(409, match.phone("join", null).status)
        assertNotNull(board().table)
    }

    @Test fun aSecondPhoneInTheLobbyTakesTheComputersPlace() {
        assertFalse(match.act("computer 1"))
        val a = join()
        assertTrue(match.act("computer 1"))
        assertTrue(match.act("computer"))
        assertFalse(board().players[1].joined)
        assertTrue(match.act("computer 1"))
        val b = join()
        assertEquals(listOf(0, 1), listOf(a, b).map { view(it).player })
        assertEquals(listOf("", ""), names())
        assertFalse(match.act("computer 1"))
    }

    @Test fun nobodyElseIsCalledComputer() {
        val a = join()
        for (name in listOf("Computer", " computer ", "COMPUTER")) assertEquals(422, rename(a, name))
        assertEquals(200, rename(a, "Computer 2"))
    }

    @Test fun onlyTheComputerAnswersForItself() {
        val state = MOMENTS.first { it.name == "turn" }.state!!
        val table = Match(BOOK, { now }, { _, _ -> Rehearsal(listOf(state)) })
        val a = table.phone("join", null).cookie!!
        assertTrue(table.act("swap-sides"))
        assertTrue(table.act("computer 0"))
        table.chooseDecks(a)
        assertTrue(table.act("start"))
        val ask = json.decodeFromString<BoardView>(table.board()).asks.single()
        assertEquals(0 to emptyList<OptionView>(), ask.player to ask.options)
        assertFalse(table.act("answer ${ask.id} end"))
        assertEquals(409, table.phone("answer", a, "${ask.id} end").status)
        val answer = table.thought()!!()
        assertTrue(table.answerForComputer(answer))
        assertFalse(table.answerForComputer(answer))
        assertNull(table.thought())
    }

    @Test fun aComputerThatFailsStillAnswers() {
        val broken = State(List(2) { Side(emptyList()) }, phase = Phase.Turn, asks = listOf(Ask(5, 1, Kind.Menu, listOf(Attack(0), EndTurn))))
        val table = Match(BOOK, { now }, { _, _ -> Rehearsal(listOf(broken)) })
        table.chooseDecks(table.phone("join", null).cookie!!)
        assertTrue(table.act("computer 1") && table.act("start"))
        assertThrows(Exception::class.java) { Computer(FIRST_DECKS.map(BOOK::deck), 1).decide(broken) }
        assertTrue(table.answerForComputer(table.thought()!!()))
    }

    private val deals = mutableListOf<List<State>>()
    private fun playing(vararg names: String): Pair<Match, List<String>> {
        val states = names.map { name -> (MOMENTS + PHONE_MOMENTS).first { it.name == name }.state!! }
        val table = Match(BOOK, { now }, { _, _ -> deals += states; Rehearsal(states) })
        val tokens = List(2) { table.phone("join", null).cookie!! }
        table.chooseDecks(*tokens.toTypedArray())
        assertTrue(table.act("start"))
        return table to tokens
    }
    private fun Match.view(token: String) = json.decodeFromString<PhoneView>(phone("status", token).body)
    private fun Match.table() = json.decodeFromString<BoardView>(board())
    private fun Match.send(action: String, token: String, text: String = "") = phone(action, token, text).status
    private fun PhoneView.card(number: String) = hand.first { it.card == number }.id

    @Test fun bothAnswersToOneKnockOutCountAndAResendIsNotPlayedTwice() {
        val (table, phones) = playing("knockout", "result")
        val (near, far) = phones
        assertEquals(409, table.send("answer", near, "35 prize:2"))
        assertEquals(200, table.send("answer", far, "35 prize:2"))
        assertEquals(32, table.table().step)
        assertEquals(200, table.send("answer", far, "35 prize:2"))
        assertEquals(409, table.send("answer", far, "35 prize:3"))
        assertEquals(32, table.table().step)
        assertEquals(200, table.send("answer", near, "36 pokemon:3"))
        assertEquals(Result(0, listOf(Reason.Prizes)), table.table().table!!.result)
    }

    @Test fun phonesGetAReasonForEveryRefusedAnswer() {
        val (table, phones) = playing("lure", "turn")
        val (near, far) = phones
        assertEquals(409, table.send("answer", near, "26 pokemon:3"))
        assertEquals(422, table.send("answer", far, "26"))
        assertEquals(422, table.send("answer", far, "26 pokemon:5"))
        assertEquals(409, table.send("answer", far, "x"))
        assertEquals(403, table.send("dance", far))
        assertTrue(table.act("answer 26 pokemon:3"))
        for (key in listOf("attack:1", "retreat:3:Fire", "retreat:3")) assertEquals(422, table.send("answer", near, "20 $key"))
        assertEquals(409, table.send("answer", far, "20 attack:0"))
        assertEquals(200, table.send("answer", near, "20 end"))
    }

    @Test fun aPhoneAttacksRetreatsAndLuresOnceEvenIfItAsksAgain() {
        for ((moment, player, answer) in listOf(Triple("turn", 0, "20 attack:0"), Triple("turn", 0, "20 retreat:3:Grass"), Triple("lure", 1, "26 pokemon:4"))) {
            val (table, phones) = playing(moment, "coin", "coin")
            assertEquals(answer, 200, table.send("answer", phones[player], answer))
            val after = table.board()
            assertEquals(listOf(52), table.table().asks.map { it.id })
            assertEquals(answer, 200, table.send("answer", phones[player], answer))
            assertFalse(table.act("answer $answer"))
            assertEquals(after, table.board())
        }
    }

    @Test fun anEmptyPickAndPickOrderReachTheEngine() {
        val received = mutableListOf<List<String>>()
        val state = MOMENTS.first { it.name == "setup" }.state!!
        val engine = Rehearsal(listOf(state))
        val table = Match(BOOK, { now }, { _, _ -> object : Engine by engine {
            override val state get() = engine.state
            override fun answer(ask: Int, player: Int, picks: List<String>) = engine.answer(ask, player, picks).also { received += picks }
        } })
        val (near, far) = List(2) { table.phone("join", null).cookie!! }
        table.chooseDecks(near, far)
        table.act("start")
        assertFalse(table.act("answer 3"))
        val (first, second) = table.view(near).ask!!.options.map { it.key }
        assertEquals(200, table.send("answer", near, "3 $second $first"))
        assertEquals(listOf(listOf(second, first)), received)
        assertEquals(422, table.send("answer", far, "2"))
        val (again, others) = playing("setup")
        assertEquals(200, again.send("answer", others[0], "3"))
    }

    @Test fun boardAnswersOnlyWhatItShows() {
        val (table, phones) = playing("turn", "knockout")
        val grass = table.view(phones[0]).card("99")
        assertFalse(table.act("answer 20 play:$grass:1"))
        assertFalse(table.act("answer 20"))
        assertFalse(table.act("answer 21 end"))
        assertFalse(table.act("answer"))
        assertEquals(17, table.table().step)
        assertTrue(table.act("answer 20 attack:0"))
        assertTrue(table.act("answer 36 pokemon:1"))
        assertTrue(table.act("answer 35 prize:1"))
    }

    @Test fun anAimIsReplacedCancelledAndPlayedFromBoard() {
        val (table, phones) = playing("turn", "knockout")
        val (near, far) = phones
        val hand = table.view(near)
        val starmie = hand.card("64")
        assertEquals(200, table.send("aim", near, "20 ${hand.card("99")}"))
        val old = table.table().aim!!
        assertEquals(listOf(1, 3, 4), old.targets)
        assertEquals(200, table.send("aim", near, "20 $starmie"))
        val aim = table.table().aim!!
        assertEquals(listOf(3), aim.targets)
        assertEquals(starmie, table.view(near).aim!!.from)
        assertFalse(table.act("target ${old.id} 3"))
        assertFalse(table.act("target ${aim.id} 1"))
        assertFalse(table.act("target ${aim.id}"))
        assertEquals(409, table.send("aim", far, "20 $starmie"))
        assertEquals(409, table.send("aim", far, "20"))
        assertEquals(422, table.send("aim", near, "20 ${hand.card("33")}"))
        assertEquals(422, table.send("aim", near, "20 x"))
        assertEquals(aim, table.table().aim)
        assertEquals(200, table.send("aim", near, "20"))
        assertNull(table.table().aim)
        assertFalse(table.act("target ${aim.id} 3"))
        table.send("aim", near, "20 $starmie")
        assertTrue(table.act("target ${table.table().aim!!.id} 3"))
        assertNull(table.table().aim)
        assertEquals(listOf(35, 36), table.table().asks.map { it.id })
    }

    @Test fun anAimEndsWithAnAnswerOrAnAbsentPhone() {
        val (table, phones) = playing("turn", "turn")
        val (near, far) = phones
        val grass = table.view(near).card("99")
        table.send("aim", near, "20 $grass")
        now += 3999
        table.send("status", far)
        assertNotNull(table.table().aim)
        val aim = table.table().aim!!.id
        now += 1
        assertFalse(table.act("target $aim 1"))
        assertNull(table.table().aim)
        table.send("aim", near, "20 $grass")
        now += 4000
        assertNull(table.view(near).aim)
        table.send("aim", near, "20 $grass")
        assertEquals(200, table.send("answer", near, "20 play:$grass:1"))
        assertNull(table.view(near).aim)
    }

    @Test fun aNewPhoneTakesTheReleasedSideAndItsName() {
        val (table, phones) = playing("knockout")
        val (near, far) = phones
        table.send("name", far, "Misty")
        val hand = table.view(far).hand
        assertFalse(table.act("release 2"))
        assertFalse(table.act("release"))
        assertTrue(table.act("release 1"))
        assertFalse(table.act("release 1"))
        assertEquals(410, table.send("status", far))
        assertEquals(410, table.send("answer", far, "35 prize:1"))
        assertEquals(PlayerView("Misty", true, joined = false, present = false), table.view(near).players[1])
        val replacement = table.phone("join", null).cookie!!
        val view = table.view(replacement)
        assertEquals(1, view.player)
        assertEquals(hand, view.hand)
        assertEquals("Misty", view.players[1].name)
        assertEquals(410, table.send("join", far))
        assertEquals(200, table.send("answer", replacement, "35 prize:1"))
    }

    @Test fun rematchDealsAgainOnceAndForgetsOldAnswers() {
        val (table, phones) = playing("knockout", "result")
        val (near, far) = phones
        assertEquals(409, table.send("rematch", near))
        assertFalse(table.act("rematch"))
        table.send("answer", near, "36 pokemon:3")
        table.send("answer", far, "35 prize:1")
        assertEquals(200, table.send("rematch", near))
        assertEquals(409, table.send("rematch", far))
        assertEquals(2, deals.size)
        assertEquals(31, table.table().step)
        assertEquals(200, table.send("answer", near, "36 pokemon:3"))
        assertEquals(32, table.table().step)
        table.send("answer", far, "35 prize:1")
        assertTrue(table.act("rematch"))
        assertEquals(3, deals.size)
    }

    @Test fun changingDecksAfterAResultKeepsTheTableAndNeverEndsARunningMatch() {
        val (table, phones) = playing("knockout", "result")
        val (near, far) = phones
        table.send("name", near, "Ash")
        table.send("name", far, "Misty")
        val code = table.code
        val before = table.table().players
        fun refused() {
            for (phone in phones) assertEquals(409, table.send("change-decks", phone))
            assertFalse(table.act("change-decks"))
            assertEquals(403, table.send("end-match", near))
        }
        refused()
        assertNotNull(table.table().table)
        table.send("answer", near, "36 pokemon:3")
        table.send("answer", far, "35 prize:1")
        assertEquals(200, table.send("change-decks", far))
        refused()
        assertNull(table.view(near).table)
        assertEquals(before.map { it.copy(chosen = false) }, table.table().players)
        assertEquals(listOf(null, null), phones.map { table.view(it).deck })
        assertEquals(code, table.code)
        assertEquals(409, table.send("rematch", near))
        assertEquals(200, table.send("deck", near, "0 Zap!"))
        assertEquals(409, table.send("start", far))
        assertEquals(200, table.send("deck", far, "1 Brushfire"))
        assertEquals(200, table.send("start", far))
        assertEquals(2, deals.size)
        assertEquals(listOf("Zap!", "Brushfire"), table.save().decks)
        refused()
        assertEquals(31, table.table().step)
        assertEquals(200, table.send("answer", near, "36 pokemon:3"))
        assertEquals(32, table.table().step)
        table.send("answer", far, "35 prize:1")
        assertTrue(table.act("change-decks"))
        assertNull(table.table().table)
    }

    @Test fun boardEndsARunningMatchAndNoOldThoughtReachesTheNext() {
        val state = MOMENTS.first { it.name == "turn" }.state!!
        val table = Match(BOOK, { now }, { _, _ -> Rehearsal(listOf(state)) })
        val phone = table.phone("join", null).cookie!!
        assertFalse(table.act("end-match"))
        table.chooseDecks(phone)
        assertTrue(table.act("swap-sides") && table.act("computer 0") && table.act("start"))
        val old = table.thought()!!()
        assertTrue(table.act("end-match"))
        assertNull(table.table().table)
        assertFalse(table.answerForComputer(old))
        table.chooseDecks(phone)
        assertTrue(table.act("start"))
        assertFalse(table.answerForComputer(old))
        assertEquals(state.step, table.table().step)
        assertTrue(table.answerForComputer(table.thought()!!()))
    }
}
