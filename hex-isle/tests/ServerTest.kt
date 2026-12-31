package isle

import java.io.File
import java.net.ServerSocket
import java.net.Socket
import java.nio.file.Files
import kotlin.random.Random
import kotlinx.serialization.json.*
import org.junit.After
import org.junit.Assert.*
import org.junit.Test

class ServerTest {
    private val folder = Files.createTempDirectory("hex-isle").toFile()
    private val port = ServerSocket(0).use { it.localPort }
    private var address: String? = "127.0.0.1"
    private var host = open()

    private fun open() = Host(folder, "<html>\"LAYOUT\"</html>", port) { address }.also { it.follow() }
    private fun view() = Json.parseToJsonElement(host.view()).jsonObject

    @After fun close() {
        host.stop()
        folder.deleteRecursively()
    }

    private class Response(val status: Int, val head: String, val body: String) {
        val cookie = Regex("seat=(\\w+)").find(head)?.groupValues?.get(1)
    }

    private fun send(path: String, body: String? = null, cookie: String? = null, tap: String = secret(12), to: String = "127.0.0.1",
        origin: String = "http://$to:$port", name: String = "$to:$port"): Response = Socket(to, port).use { socket ->
        socket.soTimeout = 5000
        val lines = mutableListOf("${if (body == null) "GET" else "POST"} $path HTTP/1.1", "Host: $name", "Connection: close")
        if (body != null) lines += listOf("Origin: $origin", "X-Tap: $tap", "Content-Length: ${body.length}")
        if (cookie != null) lines += "Cookie: seat=$cookie"
        socket.getOutputStream().write((lines.joinToString("\r\n") + "\r\n\r\n" + body.orEmpty()).toByteArray())
        val text = socket.getInputStream().readBytes().decodeToString()
        Response(text.split(' ')[1].toInt(), text.substringBefore("\r\n\r\n"), text.substringAfter("\r\n\r\n"))
    }

    private val code get() = host.table.code

    @Test fun onlyThisPageOnThisAddress() {
        val page = send("/$code/")
        assertEquals(200, page.status)
        assertTrue(page.body.contains("\"tiles\":[["))
        assertEquals(404, send("/abcdefgh/").status)
        assertEquals(404, send("/abcdefgh/play", "").status)
        assertEquals(200, send("/$code/play", "").status)
        assertEquals("another site", 403, send("/$code/play", "", origin = "http://example.test").status)
        assertEquals("another name for this address", 403, send("/$code/play", "", name = "example.test:$port").status)
        val seat = send("/$code/play", "sit:0")
        assertTrue(seat.head, seat.head.contains("HttpOnly") && seat.head.contains("SameSite=Strict"))
    }

    /** A whole game of four phones. Every answer is exactly the text of that place, which SecretTest reads for clues. */
    @Test fun aWholeGame() {
        val cookies = (0..3).map { send("/$code/play", "sit:$it").cookie!! }
        assertEquals(4, cookies.toSet().size)
        assertEquals(Result.DONE, host.table.act("start"))
        val bot = Bot(Random(2))
        var steps = 0
        while (host.table.game.phase != Phase.OVER) {
            val (player, command) = bot.step(host.table.game)
            val answer = send("/$code/play", command, cookies[player])
            assertEquals(command, 200, answer.status)
            assertEquals(host.table.phoneView(player), answer.body)
            assertNull("no cookie of a seat is sent again", answer.cookie)
            val other = (player + 1 + steps++ % 3) % 4
            assertEquals(host.table.phoneView(other), send("/$code/play", "", cookies[other]).body)
        }
        assertTrue(steps > 100)
    }

    @Test fun afterARestart() {
        val cookie = send("/$code/play", "sit:2").cookie!!
        val link = host.link()
        host.stop()
        host = open()
        assertEquals(link, host.link())
        assertTrue(send("/$code/play", "", cookie).body.contains("\"isSeated\":true"))
    }

    @Test fun boardGetsAnotherAddressOrNone() {
        send("/$code/play", "sit:2")
        address = null
        host.follow()
        view().run { assertEquals("\"\"", get("link").toString()); assertEquals("\"Phones need Wi-Fi.\"", get("trouble").toString()) }
        assertEquals("the table goes on", Result.DONE, host.table.act("sit:0"))
        address = "localhost"
        host.follow()
        assertEquals("http://localhost:$port/$code/", host.link())
        assertEquals("\"\"", view()["trouble"].toString())
        assertEquals(200, send("/$code/play", "sit:2", to = "localhost").status)
        assertEquals("the phone asks for its place again", "[2]", view()["claims"].toString())
    }

    @Test fun aServerThatCannotStart() {
        val uncaught = mutableListOf<Throwable>()
        Thread.setDefaultUncaughtExceptionHandler { _, error -> uncaught += error }
        host.stop()
        ServerSocket(port, 5, java.net.InetAddress.getByName("127.0.0.1")).use {
            host = open()
            assertEquals("\"Phones cannot join now.\"", view()["trouble"].toString())
            for (place in 0..2) assertEquals(Result.DONE, host.table.act("sit:$place"))
            assertEquals(Result.DONE, host.table.act("start"))
        }
        host.follow()
        assertEquals("it tries again", "http://127.0.0.1:$port/$code/", host.link())
        assertEquals("on Board any uncaught error closes the app", emptyList<Throwable>(), uncaught)
    }

    @Test fun savedGamesThatCannotBeRead() {
        val file = File(folder, "table.json")
        for (text in listOf("", "{\"version\":1", "{\"version\":2}", "[]", "null")) {
            host.stop()
            file.writeText(text)
            host = open()
            assertEquals("a clean start after $text", "false", view()["isPlaying"].toString())
            assertEquals(text, File(folder, "table.json.unreadable").readText())
        }
        val old = File(folder, "hex-isle.save").apply { writeText("{\"seated\": [0, 1, 2], \"version\": 1}") }
        host.stop()
        host = open()
        assertEquals("false", view()["isPlaying"].toString())
        assertTrue("the version without phones finds its game again", old.exists())
    }

    @Test fun aFullDisk() {
        File(folder, "table.json.new").mkdir()
        assertEquals("the game goes on", Result.DONE, host.table.act("sit:0"))
        assertEquals("true", view()["unsaved"].toString())
    }
}
