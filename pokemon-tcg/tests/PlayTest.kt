package pokemon

import java.io.File
import java.util.concurrent.CompletableFuture
import kotlinx.serialization.decodeFromString
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Whole matches on the real rules, server, phone page and Board table together. */
class PlayTest : Phones() {
    private val a = "ash-" + nonce().take(6)
    private val b = "misty-" + nonce().take(6)
    private val phones = listOf(a, b)
    private val games = mutableListOf<Game>()
    private lateinit var server: TableServer
    private lateinit var table: LiveTable

    private val state get() = synchronized(server) { games.last().state }
    private fun board() = json.decodeFromString<BoardView>(server.board())
    private fun active(player: Int) = board().table!!.sides[player].active!!
    private fun askOf(player: Int) = board().asks.first { it.player == player }.id
    private fun pokemon(player: Int, name: String) = state.sides[player].let { listOfNotNull(it.active) + it.bench }
        .first { DEALT[it.stack.last()].name == name }.id

    private fun answerOnBoard(player: Int, key: String) = table.tap("answer ${askOf(player)} $key")
    private fun aimOnBoard(pokemon: Int) = table.tap("target ${board().aim!!.id} $pokemon")
    private fun together(vararg taps: () -> Unit) = taps.map { CompletableFuture.runAsync(it) }.forEach { it.join() }

    private fun tapTarget(session: String, place: String) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "[...document.querySelectorAll('.targets button')].find(one => one.textContent.includes('$place')).dataset.target = 1")
        browser(session, "click", "[data-target]")
    }

    private fun aim(session: String, card: String) {
        tapCard(session, card)
        says(session, "status", "Tap a glowing Pokémon on Board, or here")
    }

    private fun comingLater(session: String) {
        wait(session, "document.querySelector('#dock p')?.textContent === 'Coming in the next build'")
        assertEquals("0", browser(session, "eval", "document.querySelectorAll('#dock .main').length"))
    }

    private fun takePrizeAndReplace(winner: String, prize: Int, loser: String, place: String) = together(
        { tap(winner, "Prize $prize") },
        {
            wait(loser, "document.querySelector('#question .pokemon') && performance.now() > guardedUntil")
            browser(loser, "eval", "[...document.querySelectorAll('#question .pokemon')].find(one => one.textContent.includes('$place')).dataset.row = 1")
            browser(loser, "click", "[data-row]")
        }
    )

    private fun shot(name: String) {
        val folder = System.getenv("MATCH_CAPTURES") ?: return
        val step = board().step
        for (session in phones) wait(session, "view.step === $step && !document.body.classList.contains('sending')")
        table.capture(name)
        for ((session, who) in phones.zip(listOf("ash", "misty"))) {
            wait(session, "[...document.images].every(image => image.complete)")
            browser(session, "screenshot", "$folder/match-$name-$who.png")
        }
        assertEquals("the match moved during $name", step, board().step)
    }

    private fun play(vararg chances: Chance, match: () -> Unit) {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val left = chances.toMutableList()
        server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(), ::picture) {
            Match(BOOK, newGame = { decks -> Game(decks, left.removeAt(0)).also(games::add) })
        }
        server.start()
        table = LiveTable(server)
        try {
            for ((session, name) in phones.zip(listOf("Ash", "Misty"))) {
                browser(session, "open", server.url)
                browser(session, "set", "viewport", "390", "844", "2")
                wait(session, "!document.querySelector('#rename').closest('[hidden]')")
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                tap(session, "Save name")
                says(session, "player", name)
            }
            match()
            table.assertNoErrors()
        } finally {
            for (session in phones) browser(session, "close")
            server.stop()
            table.close()
        }
    }

    // Each player's cards in the order they come: seven in hand, the bonus card for Ash, six Prizes, then one a turn.
    private val planned get() = Script(true, tops = listOf(
        "65 35 44 102 102 6 91" + " 102" + " 99 99 90 64 30 94" + " 99 102 33 102 69 99 99 99",
        "98 98 99 24 75 94 81",
        "55 55 46 68 69 99 98" + " 98 98 99 94 84 93" + " 28 99 66 12 98 99 98"
    ))

    @Test fun aPlannedMatchIsWonByPrizesAndPlayedAgain() = play(planned, Dice(11), Dice(12)) {
        shot("01-lobby")
        table.tap("start")

        title(a, "Misty has no Basic")
        assertTrue("Misty has no Basic Pokémon" in table.words())
        shot("02-mulligan")
        tap(a, "Seen")
        tap(a, "Take 1 extra card")
        for (session in phones) title(session, "Choose your Active Pokémon")
        together(
            { tapCard(a, "Staryu"); tap(a, "Make Active") },
            { tapCard(b, "Nidoran"); tap(b, "Make Active") }
        )
        title(a, "Choose your Bench")
        title(b, "Choose your Bench")
        shot("03-setup")
        for (basic in listOf("Magikarp", "Bulbasaur")) { tapCard(a, basic); tap(a, "Put on Bench") }
        for (basic in listOf("Nidoran", "Charmander", "Vulpix", "Weedle")) { tapCard(b, basic); tap(b, "Put on Bench") }
        together({ tap(a, "Ready · 2 on Bench") }, { tap(b, "Ready · 4 on Bench") })

        title(a, "Your turn")
        title(b, "Ash’s turn")
        assertEquals(listOf(45, 47), board().table!!.sides.map { it.deck })
        tapCard(a, "Bill")
        comingLater(a)
        shot("04-trainer-not-built")
        tap(a, "Back")
        aim(a, "Water Energy")
        shot("05-aiming")
        aimOnBoard(pokemon(0, "Staryu"))
        wait(a, "view.table.sides[0].energyUsed")
        answerOnBoard(0, "attack:0")
        title(b, "Your turn")
        assertEquals(20, active(1).left)
        tapCard(a, "Bill")
        comingLater(a)
        tap(a, "Back")

        aim(b, "Grass Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        tapCard(b, "Growlithe")
        tap(b, "Put on Bench")
        wait(b, "view.table.sides[1].bench.length === 5")
        answerOnBoard(1, "attack:0")
        title(a, "Your turn")
        assertEquals(10, active(0).left)

        aim(a, "Gyarados")
        aimOnBoard(pokemon(0, "Magikarp"))
        wait(a, "view.table.sides[0].bench[0].card === '6'")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        title(b, "Choose a new Active")
        shot("06-knock-out")
        takePrizeAndReplace(a, 1, b, "Bench 1")
        title(b, "Your turn")
        assertEquals("Nidoran ♂", BOOK.cards[active(1).card]!!.name)
        assertEquals(5, board().table!!.sides[0].prizes.count { it })

        aim(b, "Grass Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        answerOnBoard(1, "attack:0")
        title(b, "Take a Prize")
        answerOnBoard(1, "prize:5")
        answerOnBoard(0, "pokemon:${pokemon(0, "Gyarados")}")
        title(a, "Your turn")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        tap(a, "End turn")

        title(b, "Your turn")
        tapCard(b, "Tangela")
        tap(b, "Put on Bench")
        aim(b, "Fire Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        table.tap("retreat")
        shot("07-retreat-energy")
        table.tap("pay 1")
        shot("08-retreat-target")
        answerOnBoard(1, "retreat:${pokemon(1, "Charmander")}:Fire")
        wait(b, "view.table.sides[1].active.card === '46'")
        assertEquals(mapOf(Energy.Grass to 1), board().table!!.sides[1].bench.first { it.card == "55" }.energy)
        answerOnBoard(1, "end")

        title(a, "Your turn")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        assertTrue("Charmander took 100 damage" in table.words())
        shot("09-weakness")
        takePrizeAndReplace(a, 2, b, "Nidoran")

        title(b, "Your turn")
        browser(a, "set", "offline", "on")
        says(a, "status", "Reconnecting…")
        Thread.sleep(4200)
        assertTrue("Phone away" in table.words())
        answerOnBoard(1, "attack:0")
        title(b, "Ash’s turn")
        browser(a, "set", "offline", "off")
        title(a, "Your turn")
        assertFalse("Phone away" in table.words())
        assertEquals(40, active(0).left)

        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 3, b, "Vulpix")
        title(b, "Your turn")
        aim(b, "Ninetales")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].active.card === '12'")
        aim(b, "Fire Energy")
        assertNotNull(board().aim)
        browser(b, "reload")
        title(b, "Your turn")
        wait(b, "view.aim === null")
        assertNull(board().aim)
        aim(b, "Fire Energy")
        shot("10-aim-after-reload")
        aimOnBoard(pokemon(1, "Ninetales"))
        wait(b, "view.table.sides[1].energyUsed")
        assertTrue("Coming in the next build" in table.words())
        tap(b, "End turn")

        title(a, "Your turn")
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 4, b, "Weedle")
        title(b, "Your turn")
        aim(b, "Grass Energy")
        aimOnBoard(pokemon(1, "Weedle"))
        wait(b, "view.table.sides[1].energyUsed")
        answerOnBoard(1, "attack:0")
        title(a, "Your turn")
        assertEquals(20, active(0).left)
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 5, b, "Growlithe")
        title(b, "Your turn")
        tap(b, "End turn")
        title(a, "Your turn")
        shot("11-last-turn")
        answerOnBoard(0, "attack:0")

        title(a, "Match over")
        title(b, "Match over")
        assertEquals(Result(0, listOf(Reason.Prizes)), board().table!!.result)
        assertEquals(List(6) { false }, board().table!!.sides[0].prizes)
        assertTrue("You won!" in table.words())
        assertTrue("Ash won" in table.words())
        shot("12-result")
        val before = state.step
        tap(b, "Rematch")
        wait(a, "view.table.phase === 'Setup'")
        assertTrue(state.step < before)
        playOn("13-rematch")
        shot("14-rematch-result")
        table.tap("rematch 1")
        wait(a, "view.table.phase === 'Setup'")
        assertFalse("Match over" in table.words())
    }

    /** Plays any match to its end, now with a tap on Board, now with one on a phone. */
    private fun playOn(name: String) {
        var turns = 0
        while (state.result == null) {
            val now = state
            for (session in phones) wait(session, "view.step === ${now.step}")
            if (now.turn > turns) {
                turns = now.turn
                if (turns in listOf(1, 6)) shot("$name-turn-$turns")
            }
            val ask = now.asks.last()
            val session = phones[ask.player]
            val onBoard = now.step % 2 == 0
            when (ask.kind) {
                Kind.Mulligan -> tap(session, "Seen")
                Kind.Bonus -> tap(session, "Take 2 extra cards")
                Kind.Active -> {
                    tapCard(session, nameOf((ask.options.first() as PickCard).card))
                    tap(session, "Make Active")
                }
                Kind.Bench -> {
                    tapCard(session, nameOf((ask.options.first() as PickCard).card))
                    tap(session, "Put on Bench")
                    tap(session, "Ready · 1 on Bench")
                }
                Kind.Prize -> if (onBoard) answerOnBoard(ask.player, ask.options.last().key)
                    else tap(session, "Prize ${(ask.options.last() as PickPrize).slot + 1}")
                Kind.Replace -> if (onBoard) answerOnBoard(ask.player, ask.options.first().key)
                    else {
                        wait(session, "performance.now() > guardedUntil")
                        browser(session, "find", "first", "#question .pokemon", "click")
                    }
                Kind.Menu -> takeAction(session, ask, onBoard)
                else -> error("${ask.kind} is not in this build")
            }
            val deadline = System.currentTimeMillis() + 10_000
            while (state.step == now.step) {
                assertTrue("$ask was not answered", System.currentTimeMillis() < deadline)
                Thread.sleep(20)
            }
        }
        for (session in phones) title(session, "Match over")
        println("Rematch: ${state.result} on turn ${state.turn} after ${state.step} answers")
    }

    private fun nameOf(card: Int) = DEALT[card].name.substringBefore(" ♂")

    private fun takeAction(session: String, ask: Ask, onBoard: Boolean) {
        val plays = ask.options.filterIsInstance<Play>()
        val play = plays.find { DEALT[it.card].kind == CardKind.Pokemon }
            ?: plays.find { it.target == state.sides[ask.player].active!!.id }
        val attack = ask.options.filterIsInstance<Attack>().lastOrNull()
        when {
            play != null && play.target == null -> {
                tapCard(session, nameOf(play.card))
                tap(session, "Put on Bench")
            }
            play != null -> {
                aim(session, nameOf(play.card))
                if (onBoard) aimOnBoard(play.target!!)
                else {
                    val place = state.sides[ask.player].bench.indexOfFirst { it.id == play.target }
                    tapTarget(session, if (place < 0) "Active" else "Bench ${place + 1}")
                }
            }
            attack != null -> answerOnBoard(ask.player, attack.key)
            onBoard -> answerOnBoard(ask.player, "end")
            else -> tap(session, "End turn")
        }
    }
}
