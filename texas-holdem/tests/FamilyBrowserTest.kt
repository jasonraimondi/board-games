package family

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import symbols.nonce

class FamilyBrowserTest {
    private fun browser(session: String, vararg command: String): String {
        val process = ProcessBuilder("agent-browser", "--session", session,
            "--allowed-domains", "127.0.0.1", *command).redirectErrorStream(true).start()
        val result = process.inputStream.bufferedReader().readText().trim()
        assertEquals("Browser: ${command.first()} ${if (command.first() == "wait") command.last() else ""}",
            0, process.waitFor())
        return result
    }

    @Test fun twoPhonesPlayAndReset() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val top = "KS KH AS AH 2D 3C 6S 9C TD".split(" ")
        val server = FamilyServer("127.0.0.1", File("../../phone/family.html").readText(),
            FamilyTable(game = Holdem { top + (deck() - top.toSet()) }))
        val a = "ha-" + nonce().take(6)
        val b = "hb-" + nonce().take(6)
        fun wait(session: String, expression: String) { browser(session, "wait", "--fn", expression) }
        fun press(session: String) {
            browser(session, "hover", "#peek")
            browser(session, "mouse", "down")
            wait(session, "document.querySelectorAll('#cards .face').length === 2")
        }
        val hidden = "!document.querySelector('#cards .face')"
        val enabled = "!document.querySelector('#peek').disabled"
        server.start()
        var running = true
        try {
            for ((i, session) in listOf(a, b).withIndex()) {
                browser(session, "open", server.url)
                wait(session, "document.querySelector('#seat').textContent === 'Seat ${i + 1}'")
                assertEquals("true", browser(session, "eval",
                    "document.cookie === '' && localStorage.length === 0 && sessionStorage.length === 0"))
            }
            fun rename(session: String, name: String) {
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                browser(session, "press", "Enter")
            }
            val markup = "<b>Dad</b>"
            val named = "document.querySelector('#player').textContent === '$markup' && " +
                "!document.querySelector('#player *')"
            rename(a, markup)
            wait(a, named)
            wait(a, "document.querySelector('#naming').hidden")
            rename(a, "Al\uD83C\uDCA1")
            wait(a, "document.querySelector('#name-error').textContent !== ''")
            browser(a, "click", "#cancel-name")
            wait(a, named)
            wait(b, "document.querySelector('#player').textContent === ''")
            val turn = "document.body.classList.contains('turn') && " +
                "document.querySelector('#status').textContent.startsWith('Your turn')"
            val waiting = "!document.body.classList.contains('turn') && " +
                "!document.querySelector('#status').textContent.startsWith('Your turn')"
            wait(a, waiting)
            server.play("setup:100:5:10")
            server.play("deal")
            wait(a, enabled)
            wait(b, enabled)
            wait(a, turn)
            wait(b, waiting)
            wait(a, hidden)
            press(a)
            press(b)
            val read = "document.querySelector('#cards').textContent"
            val original = browser(a, "eval", read)
            assertTrue(original != browser(b, "eval", read))
            browser(a, "mouse", "up")
            wait(a, hidden)
            browser(b, "eval", "window.dispatchEvent(new Event('blur'))")
            wait(b, hidden)
            browser(b, "mouse", "up")
            browser(a, "tab", "new", server.url)
            wait(a, "document.querySelector('#seat').textContent === 'Seat 1'")
            browser(a, "reload")
            wait(a, enabled)
            wait(a, hidden)
            wait(a, named)
            press(a)
            assertTrue(original == browser(a, "eval", read))
            browser(a, "eval", "window.dispatchEvent(new Event('pointercancel'))")
            wait(a, hidden)
            browser(a, "mouse", "up")
            press(b)
            browser(b, "eval", "window.dispatchEvent(new Event('pagehide'))")
            wait(b, hidden)
            browser(b, "mouse", "up")
            server.play("call:1")
            wait(b, turn)
            wait(a, waiting)
            for (step in listOf("check:2", "flop", "check:2", "check:1", "turn",
                "check:2", "check:1", "river", "check:2", "check:1", "show1")) server.play(step)
            val shown = "document.querySelector('#status').textContent === 'Your cards are shown on Board'"
            wait(b, "$shown && document.querySelector('#result').innerText.trim() === 'You won 20'")
            wait(a, "!document.querySelector('#request').hidden")
            wait(b, "document.querySelector('#request').hidden")
            browser(a, "click", "#decline")
            wait(a, "document.querySelector('#request').hidden")
            assertFalse(server.board().contains("\"pending\":true"))
            server.play("show1")
            wait(a, "!document.querySelector('#request').hidden")
            browser(a, "click", "#show")
            wait(a, shown)
            assertTrue(server.board().contains("\"shown\":[\""))
            server.play("end")
            val result = "document.querySelector('#result')"
            wait(a, "$result.hidden")
            server.play("deal")
            server.play("fold:2")
            wait(a, "!$result.hidden && $result.innerText.trim() === 'You won 10' && document.body.classList.contains('won')")
            wait(b, "!$result.hidden && $result.innerText.trim() === '$markup (Seat 1) won 10' && " +
                "!document.body.classList.contains('won')")
            wait(a, waiting)
            server.play("end")
            wait(a, "$result.hidden && !document.body.classList.contains('won')")
            wait(b, "$result.hidden")
            wait(a, "!document.querySelector('#leave').hidden")
            browser(a, "click", "#leave")
            wait(a, "document.querySelector('#seat').textContent === 'You left'")
            server.play("close")
            wait(b, "document.querySelector('#seat').textContent === 'Table closed'")
            for ((i, session) in listOf(b, a).withIndex()) {
                browser(session, "open", server.url)
                wait(session, "document.querySelector('#seat').textContent === 'Seat ${i+1}'")
            }
            server.play("setup:100:5:10")
            server.play("deal")
            wait(b, enabled)
            server.play("remove:2")
            wait(a, "document.querySelector('#seat').textContent === 'You were removed' && " +
                "document.querySelector('#peek').disabled")
            browser(a, "open", server.url)
            wait(a, "document.querySelector('#seat').textContent === 'Seat 2'")
            press(b)
            server.stop()
            running = false
            wait(b, hidden)
            wait(b, "document.querySelector('#peek').disabled")
        } finally {
            if (running) server.stop()
            for (session in listOf(a, b)) browser(session, "close")
        }
    }

    @Test fun phonesFollowAGameNight() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val top = "KS KH AS AH QS QH 2D 3C 6S 9C TD".split(" ")
        val server = FamilyServer("127.0.0.1", File("../../phone/family.html").readText(),
            FamilyTable(game = Holdem { top + (deck() - top.toSet()) }))
        val (a, b, late) = List(3) { "night-" + nonce().take(6) }
        fun wait(session: String, expression: String) { browser(session, "wait", "--fn", expression) }
        fun says(session: String, id: String, text: String) = wait(session, "document.querySelector('#$id').textContent === '$text'")
        fun capture(session: String, name: String) {
            val folder = System.getenv("PHONE_CAPTURES") ?: return
            browser(session, "screenshot", "$folder/$name.png")
        }
        server.start()
        try {
            for ((i, session) in listOf(a, b).withIndex()) {
                browser(session, "open", server.url)
                browser(session, "set", "viewport", "390", "844")
                says(session, "seat", "Seat ${i + 1}")
            }
            val third = java.net.URL(server.url + "join").openConnection() as java.net.HttpURLConnection
            third.requestMethod = "POST"
            third.setRequestProperty("Origin", "http://127.0.0.1:8766")
            assertEquals(200, third.responseCode)
            for (step in listOf("setup:100:5:10:15", "deal", "allin:1", "call:2", "fold:3", "flop", "turn", "river")) server.play(step)
            says(b, "result", "You won 210")
            server.play("end")
            says(a, "status", "You have no chips. Choose at Board: refill or go out.")
            capture(a, "v12-night-phone-refill")
            server.play("out:1")
            says(a, "status", "You are out \u00b7 3rd")
            wait(a, "document.querySelector('#peek').hidden")
            capture(a, "v12-night-phone-out")
            browser(a, "reload")
            says(a, "status", "You are out \u00b7 3rd")
            browser(late, "open", server.url)
            browser(late, "set", "viewport", "390", "844")
            says(late, "seat", "Game night has started")
            capture(late, "v12-night-phone-late")
            browser(b, "eval", "window.confirm = () => false")
            browser(b, "click", "#leave")
            assertTrue(server.board().contains("\"started\":true,\"over\":false"))
            browser(b, "eval", "window.confirm = () => true")
            browser(b, "click", "#leave")
            says(b, "seat", "You left")
            says(a, "status", "You finished 3rd")
            capture(a, "v12-night-phone-final")
            server.play("again")
            says(a, "status", "Waiting for the deal")
            wait(a, "!document.querySelector('#peek').hidden")
        } finally {
            server.stop()
            for (session in listOf(a, b, late)) browser(session, "close")
        }
    }
}
