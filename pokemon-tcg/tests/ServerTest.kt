package pokemon

import com.google.zxing.BinaryBitmap
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import java.net.HttpURLConnection
import java.net.ServerSocket
import java.net.URL
import java.util.concurrent.CyclicBarrier
import java.util.concurrent.Executors
import org.junit.Assert.*
import org.junit.Test

fun freePort() = ServerSocket(0).use { it.localPort }

class ServerTest {
    @Test fun isolatedSeatsAndRevocation() {
        val port = freePort()
        val server = TableServer("127.0.0.1", "hand", BOOK, port, { if (it == "6") byteArrayOf(1, 2, 3) else null })
        val pool = Executors.newFixedThreadPool(3)
        server.start()
        try {
            fun scan(): String {
                val qr = server.qr()
                val pixels = IntArray(512 * 512) { if (qr[it].toInt() == 0) 0 else 0xffffff }
                val image = BinaryBitmap(HybridBinarizer(RGBLuminanceSource(512, 512, pixels)))
                return QRCodeReader().decode(image).text
            }
            val home = "http://127.0.0.1:$port"
            val original = scan()
            assertEquals(server.url, original)
            fun call(action: String, token: String? = null, origin: String = home,
                     url: String = original, text: String? = null): HttpURLConnection {
                val connection = URL(url + action).openConnection() as HttpURLConnection
                if (action.isNotEmpty()) connection.requestMethod = "POST"
                connection.setRequestProperty("Origin", origin)
                if (token != null) connection.setRequestProperty("Cookie", token)
                connection.readTimeout = 3000
                if (text != null) {
                    connection.doOutput = true
                    connection.outputStream.use { it.write(text.toByteArray()) }
                }
                return connection
            }
            assertNull(call("").getHeaderField("Set-Cookie"))
            assertEquals(403, call("join", origin = "https://example.org").responseCode)
            assertEquals(403, call("join", "seat=unknown").responseCode)
            val start = CyclicBarrier(3)
            val claims = List(3) { pool.submit<HttpURLConnection> {
                start.await()
                call("join").also { it.responseCode }
            } }.map { it.get() }
            assertEquals(1, claims.count { it.responseCode == 409 })
            val cookies = claims.mapNotNull { it.getHeaderField("Set-Cookie") }
            assertEquals(2, cookies.toSet().size)
            assertTrue(cookies.all { it.contains("HttpOnly") && it.contains("SameSite=Strict") })
            val first = cookies.first().substringBefore(';')
            assertEquals("no-store", call("status", first).getHeaderField("Cache-Control"))
            assertEquals(200, call("name", first, text = "Zo\u00eb <b>").responseCode)
            assertEquals(422, call("name", first, text = "x".repeat(100_000)).responseCode)
            assertEquals(403, call("name", first, origin = "https://example.org", text = "Mallory").responseCode)
            assertTrue(server.board().contains("Zo\u00eb <b>"))
            assertTrue(server.act("close"))
            assertNotEquals(original, scan())
            assertEquals(404, call("").responseCode)
            assertEquals(404, call("status", first).responseCode)
            assertEquals(403, call("join", first, url = server.url).responseCode)
            assertEquals(200, call("join", url = server.url).responseCode)

            fun get(path: String) = URL(home + path).openConnection() as HttpURLConnection
            val picture = get("/cards/6.jpg")
            assertArrayEquals(byteArrayOf(1, 2, 3), picture.inputStream.readBytes())
            assertEquals("image/jpeg", picture.contentType)
            assertEquals(listOf("public, max-age=31536000, immutable"), picture.headerFields["Cache-Control"])
            assertEquals(listOf(404, 404, 404), listOf("/cards/12.jpg", "/cards/1.jpg", "/cards/..%2F6.jpg").map { get(it).responseCode })
            assertEquals("""[{"name":"Overgrowth","energy":["Grass","Water"]},{"name":"Zap!","energy":["Lightning","Psychic"]},""" +
                """{"name":"Brushfire","energy":["Grass","Fire"]},{"name":"Blackout","energy":["Water","Fighting"]},""" +
                """{"name":"Haymaker","energy":["Lightning","Fighting"]},{"name":"Rain Dance","energy":["Water"]},""" +
                """{"name":"Better Machamp","energy":["Fighting"]},{"name":"Dazed and Confused","energy":["Grass","Psychic"]},""" +
                """{"name":"Damage Swap","energy":["Fighting"]},{"name":"Buzzapdos","energy":["Lightning"]}]""",
                get("/decks.json").inputStream.reader().readText())
            assertTrue(get("/cards.json").inputStream.reader().readText().contains("\"name\":\"Gyarados\""))
        } finally {
            server.stop()
            pool.shutdownNow()
        }
    }

    private fun post(server: TableServer, action: String, cookie: String?, text: String = ""): HttpURLConnection {
        val connection = URL(server.url + action).openConnection() as HttpURLConnection
        connection.requestMethod = "POST"
        connection.setRequestProperty("Origin", server.url.substringBefore("/table"))
        if (cookie != null) connection.setRequestProperty("Cookie", cookie)
        connection.doOutput = true
        connection.outputStream.use { it.write(text.toByteArray()) }
        return connection
    }

    @Test fun twoPhonesAnsweringAtTheSameMomentBothCount() {
        val pool = Executors.newFixedThreadPool(4)
        val states = listOf("knockout", "result").map { name -> MOMENTS.first { it.name == name }.state!! }
        val server = TableServer("127.0.0.1", "hand", BOOK, freePort()) { Match(BOOK, newGame = { _, _ -> Rehearsal(states) }) }
        server.start()
        try {
            val (near, far) = List(2) { post(server, "join", null).getHeaderField("Set-Cookie").substringBefore(';') }
            for ((side, cookie) in listOf(near, far).withIndex()) assertEquals(200, post(server, "deck", cookie, "$side ${FIRST_DECKS[side]}").responseCode)
            assertTrue(server.act("start"))
            repeat(20) {
                val start = CyclicBarrier(4)
                val answers = listOf(near to "36 pokemon:3", far to "35 prize:2").flatMap { listOf(it, it) }
                val statuses = answers.map { (cookie, text) -> pool.submit<Int> {
                    start.await()
                    post(server, "answer", cookie, text).responseCode
                } }.map { it.get() }
                assertEquals(listOf(200, 200, 200, 200), statuses)
                assertTrue(server.board().contains("\"result\":{\"winner\":0"))
                assertEquals(200, post(server, "rematch", near).responseCode)
            }
        } finally {
            server.stop()
            pool.shutdownNow()
        }
    }

    @Test fun theSameAttackFromBoardAndPhoneAtTheSameMomentCountsOnce() {
        val pool = Executors.newFixedThreadPool(2)
        val states = listOf("turn", "result").map { name -> MOMENTS.first { it.name == name }.state!! }
        val server = TableServer("127.0.0.1", "hand", BOOK, freePort()) { Match(BOOK, newGame = { _, _ -> Rehearsal(states) }) }
        server.start()
        try {
            val (near, far) = List(2) { post(server, "join", null).getHeaderField("Set-Cookie").substringBefore(';') }
            for ((side, cookie) in listOf(near, far).withIndex()) assertEquals(200, post(server, "deck", cookie, "$side ${FIRST_DECKS[side]}").responseCode)
            assertTrue(server.act("start"))
            val first = List(40) {
                val start = CyclicBarrier(2)
                val phone = pool.submit<Int> { start.await(); post(server, "answer", near, "20 attack:0").responseCode }
                val board = pool.submit<Boolean> { start.await(); if (it % 2 == 0) Thread.sleep(1); server.act("answer 20 attack:0") }
                assertEquals(if (board.get()) 409 else 200, phone.get())
                assertTrue(server.board().contains("\"result\":{\"winner\":0"))
                assertEquals(200, post(server, "rematch", near).responseCode)
                board.get()
            }
            println("Board was first in ${first.count { it }} of ${first.size} attacks")
        } finally {
            server.stop()
            pool.shutdownNow()
        }
    }
}
