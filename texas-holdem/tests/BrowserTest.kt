package symbols

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Test

class BrowserTest {
    @Test fun twoPhoneSessions() {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val root = File("../..").canonicalFile
        val server = SymbolServer("127.0.0.1", File(root, "phone/index.html").readText())
        server.start()
        try {
            val test = ProcessBuilder("bash", "tests/phones.sh", server.url)
                .directory(root).redirectErrorStream(true).start()
            val log = test.inputStream.bufferedReader().readText().replace(server.url, "[table]")
            assertEquals(log, 0, test.waitFor())
            assertEquals(listOf(1, 2), server.numbers().toList())
        } finally {
            server.stop()
        }
    }
}
