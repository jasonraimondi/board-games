package pokemon

import java.io.File
import kotlinx.serialization.decodeFromString
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class BrowserTest {
    private fun browser(session: String, vararg command: String): String {
        val process = ProcessBuilder("agent-browser", "--session", session,
            "--allowed-domains", "127.0.0.1", *command).redirectErrorStream(true).start()
        val result = process.inputStream.bufferedReader().readText().trim()
        assertEquals("Browser: ${command.joinToString(" ")}\n$result", 0, process.waitFor())
        return result
    }

    private fun wait(session: String, expression: String) { browser(session, "wait", "--fn", expression) }
    private fun says(session: String, id: String, text: String) =
        wait(session, "document.querySelector('#$id').textContent === '$text'")

    private fun capture(session: String, name: String) {
        val folder = System.getenv("PHONE_CAPTURES") ?: return
        for ((width, height) in listOf("390" to "844", "360" to "640")) {
            browser(session, "set", "viewport", width, height, "2")
            wait(session, "innerWidth === $width && [...document.images].every(image => image.complete)")
            Thread.sleep(400)
            browser(session, "screenshot", "$folder/phone-$name-${width}x$height.png")
        }
    }

    private fun title(session: String, text: String) = says(session, "title", text)

    private fun tap(session: String, name: String) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "find", "role", "button", "click", "--exact", "--name", name)
    }

    private fun tapCard(session: String, name: String, nth: Int = 0) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "[...document.querySelectorAll('.screen:not([hidden]) button.card')]" +
            ".filter(card => card.textContent.startsWith('$name'))[$nth].dataset.tapped = '$name$nth'")
        browser(session, "click", "[data-tapped='$name$nth']")
    }

    @Test fun twoPhonesTakeTwoSeats() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(),
            { File("../../card-images/assets/cards/$it.jpg").takeIf(File::exists)?.readBytes() })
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

            says(a, "deck", "Overgrowth")
            says(b, "deck", "Brushfire")
            assertTrue(server.act("swap-sides"))
            says(a, "seat", "Player 2")
            says(a, "deck", "Brushfire")
            says(b, "seat", "Player 1")
            assertTrue(server.act("start"))
            wait(a, "document.querySelectorAll('#hand .card').length === 7")
            wait(b, "document.querySelectorAll('#hand .card').length === 7")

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
        val states = listOf("mulligan", "bonus", "setup", "turn", "trade", "retrieve", "energy", "lure", "knockout", "lass", "coin", "result")
            .map { name -> (MOMENTS + PHONE_MOMENTS).first { it.name == name }.state!! }
        val server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(),
            { File("../../card-images/assets/cards/$it.jpg").takeIf(File::exists)?.readBytes() }) { Match(BOOK, newGame = { Rehearsal(states) }) }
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

            title(b, "Choose a card to give up")
            says(a, "status", "Misty chooses a card")
            capture(b, "trade")
            tapCard(b, "Energy Retrieval")
            tap(b, "Give up this card")
            title(b, "Take back Energy")
            tapCard(b, "Fire Energy", 1)
            tap(b, "Take back")
            capture(b, "retrieve")
            tap(b, "Take back 1 of 2")
            title(b, "Choose an Energy")
            capture(b, "energy")
            tap(b, "Water Energy from Ivysaur")

            title(b, "Choose on Board")
            says(a, "status", "Misty chooses from your Bench")
            capture(b, "lure")
            assertTrue(server.act("answer 26 pokemon:3"))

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
            wait(a, "performance.now() > guardedUntil")
            browser(a, "find", "first", "#question .pokemon", "click")

            title(a, "Misty’s hand")
            title(b, "Ash’s hand")
            capture(a, "lass")
            tap(a, "Seen")
            tap(b, "Seen")

            title(a, "Your turn")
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
}
