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
            says(a, "status", "You have no chips. Refill or go out.")
            capture(a, "v13-phone-night-refill")
            server.play("out:1")
            says(a, "status", "You are out \u00b7 3rd")
            wait(a, "document.querySelector('#peek').hidden")
            capture(a, "v13-phone-night-out")
            browser(a, "reload")
            says(a, "status", "You are out \u00b7 3rd")
            browser(late, "open", server.url)
            browser(late, "set", "viewport", "390", "844")
            says(late, "seat", "Game night has started")
            capture(late, "v13-phone-night-late")
            browser(b, "eval", "window.confirm = () => false")
            browser(b, "click", "#leave")
            assertTrue(server.board().contains("\"started\":true,\"over\":false"))
            browser(b, "eval", "window.confirm = () => true")
            browser(b, "click", "#leave")
            says(b, "seat", "You left")
            says(a, "status", "You finished 3rd")
            capture(a, "v13-phone-night-final")
            server.play("again")
            says(a, "status", "Waiting for the deal")
            wait(a, "!document.querySelector('#peek').hidden")
        } finally {
            server.stop()
            for (session in listOf(a, b, late)) browser(session, "close")
        }
    }

    @Test fun twoPhonesBetAWholeHand() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val top = "KS KH AS AH 2D 3C 6S 9C TD".split(" ")
        val server = FamilyServer("127.0.0.1", File("../../phone/family.html").readText(),
            FamilyTable(game = Holdem { top + (deck() - top.toSet()) }))
        val (a, b) = List(2) { "bet-" + nonce().take(6) }
        fun wait(session: String, expression: String) { browser(session, "wait", "--fn", expression) }
        fun says(session: String, id: String, text: String) = wait(session, "document.querySelector('#$id').textContent === '$text'")
        fun capture(session: String, name: String) {
            val folder = System.getenv("PHONE_CAPTURES") ?: return
            browser(session, "screenshot", "$folder/v13-phone-$name.png")
        }
        val reachable = """(() => {
            const buttons = [...document.querySelectorAll('#dock button, #dock input')].filter(b => b.offsetParent);
            const boxes = buttons.map(b => b.getBoundingClientRect());
            return document.documentElement.scrollHeight <= innerHeight && document.documentElement.scrollWidth <= innerWidth &&
                boxes.every(b => b.width >= 44 && b.height >= 44 && b.top >= 0 && b.bottom <= innerHeight && b.left >= 0 && b.right <= innerWidth) &&
                boxes.every((b, i) => boxes.every((c, j) => i === j || b.right <= c.left || c.right <= b.left || b.bottom <= c.top || c.bottom <= b.top));
        })()"""
        fun ready(session: String, button: String) {
            wait(session, "document.querySelector(\"$button\")?.offsetParent && !document.querySelector(\"$button\").disabled")
            browser(session, "wait", "500")
            assertEquals("$button within reach", "true", browser(session, "eval", reachable))
        }
        fun tap(session: String, button: String) {
            ready(session, button)
            browser(session, "click", button)
        }
        fun move(session: String, choice: String) = tap(session, "#moves [value='$choice']")
        fun board(text: String) {
            val limit = System.currentTimeMillis() + 5000
            while (text !in server.board() && System.currentTimeMillis() < limit) Thread.sleep(20)
            assertTrue(text, text in server.board())
        }
        server.start()
        try {
            for ((session, size) in listOf(a to listOf("390", "844"), b to listOf("360", "640"))) {
                browser(session, "open", server.url)
                browser(session, "set", "viewport", size[0], size[1])
                wait(session, "document.querySelector('#seat').textContent.startsWith('Seat')")
            }
            browser(b, "click", "#rename")
            browser(b, "fill", "#name", "Maximilianna")
            browser(b, "press", "Enter")
            server.play("setup:1000:5:10")
            server.play("deal")

            says(a, "status", "Your turn! 5 to call")
            ready(a, "#moves [value=raise]")
            capture(a, "my-turn")
            says(b, "status", "Release to hide your cards")
            wait(b, "document.querySelector('#play').hidden")
            assertEquals("true", browser(b, "eval", reachable))
            capture(b, "small-waiting")
            browser(a, "hover", "#peek")
            browser(a, "mouse", "down")
            wait(a, "document.querySelectorAll('#cards .face').length === 2")
            browser(a, "wait", "900")
            assertEquals("true", browser(a, "eval", "document.querySelectorAll('#cards .face').length === 2"))
            capture(a, "peek-my-turn")
            browser(a, "hover", "#moves [value=call]")
            browser(a, "mouse", "up")
            wait(a, "!document.querySelector('#cards .face')")
            board("\"pot\":15,")

            move(a, "raise")
            says(a, "commit", "Raise to 20")
            tap(a, "#chips [value='25']")
            says(a, "range", "Add 40 now \u00b7 955 left")
            capture(a, "amount")
            tap(a, "#commit")
            board("\"pot\":55,")
            wait(a, "document.querySelector('#play').hidden")

            says(b, "status", "Your turn! 35 to call")
            ready(b, "#moves [value=call]")
            capture(b, "small-my-turn")
            move(b, "call")
            board("\"pot\":90,")
            server.play("flop")
            wait(a, "document.querySelector('#community').textContent === '2\u26663\u26636\u2660'")

            move(b, "fold")
            says(b, "question", "Fold for free?")
            ready(b, "#agree")
            capture(b, "small-free-fold")
            tap(b, "#asking .cancel")
            move(b, "check")
            says(a, "status", "Your turn! Free to check")
            move(a, "bet")
            says(a, "size-title", "Bet")
            browser(a, "fill", "#amount", "9")
            says(a, "range", "Enter a total from 10 to 955")
            wait(a, "document.querySelector('#commit').disabled")
            browser(a, "fill", "#amount", "50")
            tap(a, "#commit")
            board("\"pot\":140,")
            move(b, "raise")
            says(b, "commit", "Raise to 100")
            ready(b, "#commit")
            capture(b, "small-amount")
            tap(b, "#commit")
            board("\"pot\":240,")
            move(a, "call")
            board("\"pot\":290,")
            server.play("turn")

            move(b, "check")
            move(a, "allin")
            says(a, "detail", "Add all 855 chips now, for a total of 855 this street.")
            ready(a, "#agree")
            capture(a, "all-in")
            tap(a, "#agree")
            board("\"pot\":1145,")
            says(b, "moves", "FoldCall all-in 855")
            move(b, "call")
            ready(b, "#agree")
            capture(b, "small-all-in")
            board("\"pot\":1145,")
            tap(b, "#agree")
            board("\"pot\":2000,")
            server.play("river")
            wait(b, "document.querySelector('#result').innerText.trim() === 'You won 2000'")
            server.play("end")

            says(a, "status", "You have no chips. Refill or stay out.")
            tap(a, "#moves [value=refill]")
            says(a, "stack", "1000")
            server.play("deal")
            wait(b, "document.querySelector('#status').textContent.startsWith('Your turn')")
            ready(b, "#moves [value=raise]")
            move(b, "raise")
            ready(b, "#commit")
            server.play("call:2")
            wait(b, "document.querySelector('#play').hidden")
            says(b, "notice", "Your turn is over.")

            wait(a, "document.querySelector('#status').textContent.startsWith('Your turn')")
            ready(a, "#moves [value=raise]")
            browser(a, "eval", "window.real = fetch; window.fetch = async (url, init) => { " +
                "if (url === 'act') await new Promise(done => setTimeout(done, 600)); return real(url, init); }; 0")
            browser(a, "eval", "document.querySelector('#moves [value=check]').click()")
            server.play("raise:1:60")
            says(a, "notice", "Not counted. The table changed before your tap arrived.")
            capture(a, "refused")
            board("\"pot\":70,")

            wait(b, "document.querySelector('#status').textContent === 'Your turn! 50 to call'")
            ready(b, "#moves [value=call]")
            browser(b, "eval", "window.real = fetch; window.sent = 0; window.fetch = async (url, init) => { " +
                "const reply = await real(url, init); if (url === 'act' && ++sent === 1) throw new TypeError('dropped'); return reply; }; 0")
            move(b, "call")
            board("\"pot\":120,")
            wait(b, "sent === 2 && !document.body.classList.contains('sending') && document.querySelector('#notice').textContent === ''")
            assertTrue(server.board().contains("\"pot\":120,"))

            server.play("flop")
            wait(a, "document.querySelector('#status').textContent.startsWith('Your turn')")
            browser(a, "eval", "window.fetch = real; 0")
            ready(a, "#moves [value=bet]")
            val revision = Regex("\"revision\":(\\d+)").find(server.board())!!.groupValues[1].toInt()
            val pool = java.util.concurrent.Executors.newSingleThreadExecutor()
            try {
                val phone = pool.submit { browser(a, "eval", "document.querySelector('#moves [value=check]').click()") }
                val counted = (1..40).count { server.act("check:1", revision).also { Thread.sleep(2) } }
                phone.get()
                assertTrue(counted <= 1)
            } finally { pool.shutdown() }
            wait(a, "!document.body.classList.contains('sending') && document.querySelector('#play').hidden")
            board("\"revision\":${revision + 1},")
            board("\"actor\":2,")
            wait(b, "document.querySelector('#status').textContent === 'Your turn! Free to check'")
            browser(b, "set", "viewport", "740", "360")
            ready(b, "#moves [value=bet]")
            capture(b, "landscape-my-turn")
            move(b, "bet")
            ready(b, "#commit")
            capture(b, "landscape-amount")
        } finally {
            server.stop()
            for (session in listOf(a, b)) browser(session, "close")
        }
    }
}
