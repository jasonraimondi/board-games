package pokemon

import org.junit.Assert.assertEquals

abstract class Phones {
    protected fun browser(session: String, vararg command: String): String {
        val process = ProcessBuilder("agent-browser", "--session", session,
            "--allowed-domains", "127.0.0.1", *command).redirectErrorStream(true).start()
        val result = process.inputStream.bufferedReader().readText().trim()
        assertEquals("Browser: ${command.joinToString(" ")}\n$result", 0, process.waitFor())
        return result
    }

    protected fun wait(session: String, expression: String) { browser(session, "wait", "--fn", expression) }
    protected fun says(session: String, id: String, text: String) =
        wait(session, "document.querySelector('#$id').textContent === '$text'")

    protected fun capture(session: String, name: String) {
        val folder = System.getenv("PHONE_CAPTURES") ?: return
        for ((width, height) in listOf("390" to "844", "360" to "640")) {
            browser(session, "set", "viewport", width, height, "2")
            wait(session, "innerWidth === $width && [...document.images].every(image => image.complete)")
            Thread.sleep(400)
            browser(session, "screenshot", "$folder/phone-$name-${width}x$height.png")
        }
    }

    protected fun title(session: String, text: String) = says(session, "title", text)

    protected fun tap(session: String, name: String) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "find", "role", "button", "click", "--exact", "--name", name)
    }

    protected fun tapCard(session: String, name: String, nth: Int = 0) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "[...document.querySelectorAll('.screen:not([hidden]) button.card')]" +
            ".filter(card => card.textContent.startsWith('$name'))[$nth].dataset.tapped = '$name$nth'")
        browser(session, "click", "[data-tapped='$name$nth']")
    }
}
