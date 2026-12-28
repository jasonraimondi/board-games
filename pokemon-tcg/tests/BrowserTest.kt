package pokemon

import java.io.File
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
        browser(session, "screenshot", "$folder/$name.png")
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
            says(late, "seat", "Table full")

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
            wait(a, "document.querySelectorAll('#hand li').length === 7")
            wait(b, "document.querySelectorAll('#hand li').length === 7")

            capture(a, "hand")

            assertTrue(server.act("close"))
            says(a, "seat", "Table closed")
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
}
