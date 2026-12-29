package pokemon

import java.io.File
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class BrowserTest : Phones() {
    @Test fun twoPhonesTakeTwoSeats() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(),
            { File("../../card-images/assets/cards/$it.jpg").takeIf(File::exists)?.readBytes() }) { Match(BOOK, newGame = { decks, _ -> Game(decks, Script(tops = listOf("46 98 98 98 24 75 94", "65 35 44 102 102 6 91"), dealt = FIRST_DECKS.reversed().flatMap(BOOK::deck))) }) }
        val (a, b, late) = List(3) { "p$it-" + nonce().take(6) }
        server.start()
        var running = true
        try {
            browser(a, "open", server.url)
            says(a, "seat", "Player 1")
            browser(b, "open", server.url)
            says(b, "seat", "Player 2")
            assertEquals("true", browser(a, "eval",
                "document.cookie === '' && localStorage.length === 0 && sessionStorage.length === 0"))
            browser(late, "open", server.url)
            says(late, "title", "Table full")

            fun rename(session: String, name: String) {
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                browser(session, "press", "Enter")
            }
            val markup = "<b>Ash</b>"
            val named = "document.querySelector('#player').textContent === '$markup' && !document.querySelector('#player *')"
            rename(a, markup)
            wait(a, named)
            rename(a, "Al\uD83C\uDCA1")
            wait(a, "document.querySelector('#name-error').textContent !== ''")
            browser(a, "click", "#cancel-name")
            browser(a, "reload")
            says(a, "seat", "Player 1")
            wait(a, named)

            fun deck(session: String, name: String) = wait(session, "[...document.querySelectorAll('#choices [aria-pressed=true]')].map(one => one.firstChild.textContent).join() === '$name'")
            fun never(session: String, name: String) = assertEquals("false", browser(session, "eval", "JSON.stringify(view).includes('$name')"))
            title(b, "Choose your deck")
            deck(b, "")
            tapDeck(b, "Brushfire")
            title(b, "Waiting for $markup")
            title(a, "Choose your deck")
            wait(a, "view.players[1].chosen")
            deck(a, "")
            tapDeck(a, "Overgrowth")
            for (session in listOf(a, b)) title(session, "Ready to start")
            deck(a, "Overgrowth")
            deck(b, "Brushfire")
            wait(b, "document.querySelector('#choices').textContent.includes('Your deck: Brushfire$markup cannot see it.')")
            browser(b, "reload")
            deck(b, "Brushfire")
            never(a, "Brushfire")
            never(b, "Overgrowth")
            assertTrue(server.act("swap-sides"))
            says(a, "seat", "Player 2")
            deck(a, "Overgrowth")
            says(b, "seat", "Player 1")
            deck(b, "Brushfire")
            never(a, "Brushfire")
            assertTrue(server.act("start"))
            wait(a, "document.querySelectorAll('#hand .card').length === 7")
            wait(b, "document.querySelectorAll('#hand .card').length === 7")

            tapCard(b, "Charmander")
            tap(b, "Make Active")
            title(b, "No other Basic Pokémon")
            tapCard(a, "Staryu")
            tap(a, "Make Active")
            says(b, "status", "Your Bench stays empty for now")
            tap(b, "Continue")
            says(b, "status", "$markup chooses a Bench")
            tap(a, "Ready · empty Bench")
            wait(a, "view.ask === null")

            assertTrue(server.act("close"))
            says(a, "title", "Table closed")
            browser(b, "open", server.url)
            says(b, "seat", "Player 1")
            server.stop()
            running = false
            says(b, "status", "Reconnecting…")
        } finally {
            if (running) server.stop()
            for (session in listOf(a, b, late)) browser(session, "close")
        }
    }

    @Test fun twoPhonesGoThroughEveryMoment() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val states = listOf("mulligan", "bonus", "setup", "turn", "trade", "retrieve", "energy", "lure", "knockout", "lass", "lass-empty", "paralyzed", "coin", "result")
            .map { name -> (MOMENTS + PHONE_MOMENTS).first { it.name == name }.state!! }
        val server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(),
            { File("../../card-images/assets/cards/$it.jpg").takeIf(File::exists)?.readBytes() }) { Match(BOOK, newGame = { _, _ -> Rehearsal(states) }) }
        fun board() = json.decodeFromString<BoardView>(server.board())
        val (a, b, spare) = List(3) { "m$it-" + nonce().take(6) }
        server.start()
        try {
            for ((session, name) in listOf(a to "Ash", b to "Misty")) {
                browser(session, "open", server.url)
                browser(session, "set", "viewport", "360", "640", "2")
                wait(session, "!document.querySelector('#rename').closest('[hidden]')")
                if (session == a) capture(a, "lobby")
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                if (session == b) capture(b, "name")
                tap(session, "Save name")
                says(session, "player", name)
                tapDeck(session, if (session == a) "Overgrowth" else "Brushfire")
            }
            assertTrue(server.act("start"))

            title(a, "Misty has no Basic")
            title(b, "Waiting for Ash")
            says(b, "status", "Ash looks at your hand")
            capture(a, "mulligan")
            tap(a, "Seen")
            title(a, "Take extra cards?")
            capture(a, "bonus")
            tap(a, "Take 2 extra cards")

            title(a, "Choose your Bench")
            title(b, "Choose your Active Pokémon")
            capture(b, "setup-active")
            tapCard(b, "Charmander")
            capture(b, "setup-active-card")
            tap(b, "Make Active")
            title(b, "Waiting for Ash")
            tapCard(a, "Magikarp")
            tap(a, "Put on Bench")
            tapCard(a, "Staryu")
            tap(a, "Put on Bench")
            capture(a, "setup-bench")
            tapCard(a, "Magikarp")
            tap(a, "Take off Bench")
            tap(a, "Ready · 1 on Bench")

            title(a, "Your turn")
            title(b, "Ash’s turn")
            capture(a, "turn")
            capture(b, "turn-other")
            tapCard(a, "Kakuna")
            capture(a, "card-not-now")
            assertNull(board().aim)
            tap(a, "Back")
            tapCard(a, "Water Energy")
            says(a, "status", "Tap a glowing Pokémon on Board, or here")
            assertEquals(listOf(1, 3, 4), board().aim!!.targets)
            tap(a, "Cancel")
            wait(a, "view.aim === null")
            assertNull(board().aim)
            tapMove(a, "Retreat")
            title(a, "Retreat")
            says(a, "status", "Choose the Energy to pay")
            capture(a, "retreat-pay")
            tap(a, "Pay 1 Water")
            says(a, "status", "Choose your new Active · nothing paid yet")
            capture(a, "retreat-target")
            assertEquals(17, board().step)
            tap(a, "Cancel")
            title(a, "Your turn")
            tapCard(a, "Potion")
            says(a, "status", "Tap a glowing Pokémon on Board, or here")
            capture(a, "aiming")
            title(b, "Ash’s turn")
            assertEquals("null", browser(b, "eval", "view.aim"))
            tap(a, "Cancel")
            tap(a, "Hide hand")
            capture(a, "hidden")
            tap(a, "Show hand")
            tap(a, "Table")
            capture(a, "table")
            browser(a, "find", "text", "Vulpix", "click")
            title(a, "Vulpix")
            capture(a, "table-card")
            tap(a, "Back")
            title(a, "Table")
            tap(a, "Back")

            browser(a, "eval", "const real = fetch; let lost = 0; window.fetch = async (url, options) => { const response = await real(url, options);" +
                " if (url === 'answer' && !lost++) throw new Error('lost'); return response; }; true")
            tapCard(a, "Grass Energy")
            tap(a, "Staryu Bench 1 · 40 HP")
            wait(a, "lost === 2")
            assertEquals(listOf(Kind.Trade), board().asks.map { it.kind })

            title(b, "Choose a card to trade")
            says(a, "status", "Misty chooses a card to trade")
            capture(b, "trade")
            tapCard(b, "Energy Retrieval")
            tap(b, "Trade this card")
            title(b, "Take back Energy")
            tapCard(b, "Fire Energy", 1)
            tap(b, "Take back")
            capture(b, "retrieve")
            tap(b, "Take back 1 of 2")
            title(b, "Choose an Energy")
            capture(b, "energy")
            tap(b, "Water Energy from Ivysaur")

            title(b, "Choose Ash’s new Active")
            says(a, "status", "Misty chooses from your Bench")
            capture(b, "lure")
            tapPokemon(b, "Starmie")

            title(a, "Choose a new Active")
            title(b, "Take a Prize")
            capture(a, "replace")
            capture(b, "prize")
            tap(a, "Your hand")
            title(a, "Your hand")
            tap(a, "Back")
            tap(b, "Prize 3")
            title(b, "Waiting for Ash")
            capture(b, "waiting")
            browser(a, "scrollintoview", "#question .pokemon")
            val (x, y) = browser(a, "eval", "(({ x, y, width, height }) => `${'$'}{Math.round(x + width / 2)} ${'$'}{Math.round(y + height / 2)}`)" +
                "(document.querySelector('#question .pokemon').getBoundingClientRect())").trim('"').split(' ')
            wait(a, "performance.now() > guardedUntil && !sending")
            browser(a, "mouse", "move", x, y)
            browser(a, "mouse", "down")
            browser(b, "eval", "fetch('name', { method: 'POST', body: 'Gary' }).then(reply => reply.status)")
            Thread.sleep(700)
            browser(a, "mouse", "up")
            wait(a, "view.players[1].name === 'Gary'")
            title(b, "Ash’s hand")
            browser(b, "eval", "fetch('name', { method: 'POST', body: 'Misty' }).then(reply => reply.status)")

            title(a, "Misty’s hand")
            title(b, "Ash’s hand")
            capture(a, "lass")
            tap(a, "Seen")
            tap(b, "Seen")

            wait(a, "document.querySelector('#question .nothing')?.textContent === 'Misty has no cards in hand.'")
            assertEquals("0", browser(a, "eval", "document.querySelectorAll('#question button').length"))
            capture(a, "lass-empty")
            tap(a, "Seen")
            tap(b, "Seen")

            title(a, "Your turn")
            assertEquals("Paralyzed,Paralyzed,Paralyzed", browser(a, "eval",
                "[...document.querySelectorAll('.move:disabled small')].map(one => one.lastChild.textContent).join()").trim('"'))
            capture(a, "turn-paralyzed")
            tap(a, "End turn")

            wait(a, "view.ask.id === 52")
            capture(a, "turn-confused")
            tapCard(a, "Bill")
            capture(a, "play")
            tap(a, "Cancel")
            tapCard(a, "Grass Energy")
            says(a, "status", "Tap a glowing Pokémon on Board, or here")
            assertTrue(server.act("target ${board().aim!!.id} 3"))

            title(a, "Match over")
            title(b, "Match over")
            capture(a, "won")
            capture(b, "lost")
            assertEquals("true", browser(a, "eval", "performance.getEntriesByType('resource').every(({ name }) => name.startsWith(location.origin))"))
            tap(b, "Rematch")
            title(a, "Misty has no Basic")

            assertTrue(server.act("release 1"))
            title(b, "Seat moved")
            says(a, "status", "Misty shows this hand and draws a new one")
            capture(b, "replaced")
            tap(a, "Seen")
            tap(a, "No extra cards")
            tap(a, "Ready · empty Bench")
            says(a, "status", "Misty must scan the code on Board")
            browser(spare, "open", server.url)
            title(spare, "Choose your Active Pokémon")
            browser(a, "set", "offline", "on")
            says(a, "status", "Reconnecting…")
            capture(a, "offline")
            browser(a, "set", "offline", "off")
            says(a, "status", "Misty chooses an Active Pokémon")
        } finally {
            server.stop()
            for (session in listOf(a, b, spare)) browser(session, "close")
        }
    }

    @Test fun phonesCarryOnAfterTheAppIsClosedAndOpened() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val states = listOf("setup", "turn", "knockout").map { name -> MOMENTS.first { it.name == name }.state!! }
        val file = File.createTempFile("match", ".json").also { it.delete() }
        val port = freePort()
        fun launch() = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, port, ::picture, SaveFile(file)) {
            Match(BOOK, newGame = { _, _ -> Rehearsal(states) }, saved = it)
        }.also { it.start() }
        var server = launch()
        fun board() = json.decodeFromString<BoardView>(server.board())
        val (a, b, spare) = List(3) { "r$it-" + nonce().take(6) }
        try {
            for ((session, name) in listOf(a to "Ash", b to "Misty")) {
                browser(session, "open", server.url)
                wait(session, "!document.querySelector('#rename').closest('[hidden]')")
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                tap(session, "Save name")
                says(session, "player", name)
                tapDeck(session, if (session == a) "Overgrowth" else "Brushfire")
            }
            val url = server.url
            assertTrue(server.act("start"))
            title(a, "Choose your Bench")
            tapCard(a, "Magikarp")
            tap(a, "Put on Bench")

            server.stop()
            for (session in listOf(a, b)) says(session, "status", "Reconnecting…")
            capture(a, "app-closed")
            server = launch()
            assertEquals(url, server.url)
            says(a, "status", "Tap Basic Pokémon, or leave it empty")
            title(b, "Choose your Active Pokémon")

            server.stop()
            tap(a, "Ready · 1 on Bench")
            says(a, "status", "No answer. Sending again…")
            server = launch()
            title(a, "Waiting for Misty")
            assertEquals(1, board().step - states.first().step)
            tapCard(b, "Charmander")
            tap(b, "Make Active")
            title(a, "Your turn")

            tapCard(a, "Water Energy")
            says(a, "status", "Tap a glowing Pokémon on Board, or here")
            server.stop()
            says(a, "status", "Reconnecting…")
            server = launch()
            says(a, "status", "Tap a glowing Pokémon on Board, or here")
            wait(a, "view.aim && !sending")
            assertEquals(listOf(1, 3, 4), board().aim!!.targets)
            tap(a, "Cancel")

            assertTrue(server.act("release 1"))
            title(b, "Seat moved")
            server.stop()
            server = launch()
            browser(spare, "open", server.url)
            title(spare, "Ash’s turn")
            browser(b, "reload")
            title(b, "Seat moved")

            tap(a, "Table")
            browser(a, "find", "text", "Vulpix", "click")
            title(a, "Vulpix")
            server.stop()
            file.writeText(json.encodeToString(json.decodeFromString<Save>(file.readText()).copy(version = ENGINE_VERSION - 1)))
            server = launch()
            for (session in listOf(a, spare)) says(session, "status", "Tap Start here or on Board")
            says(a, "seat", "Player 1")
            says(spare, "player", "Misty")
            capture(a, "after-update")
            assertEquals(Notice.OtherVersion, board().notice)
            assertTrue(server.act("start"))
            title(a, "Choose your Bench")
            title(spare, "Choose your Active Pokémon")

            server.stop()
            file.writeText("{")
            server = launch()
            for (session in listOf(a, spare)) title(session, "Table closed")
            assertEquals(Notice.Damaged, board().notice)
        } finally {
            server.stop()
            for (session in listOf(a, b, spare)) browser(session, "close")
            file.delete()
        }
    }
}
