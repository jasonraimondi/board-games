package family

import com.google.zxing.BinaryBitmap
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import kotlinx.serialization.json.*
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.CyclicBarrier
import org.junit.Assert.*
import org.junit.Test
import symbols.uncaughtWhenTaken

fun FamilyServer.play(command: String) {
    val revision = Json.parseToJsonElement(board()).jsonObject.getValue("revision").jsonPrimitive.int
    assertTrue(command, act(command, revision))
}

class FamilyServerTest {
    @Test fun aPortThatIsTaken() {
        val server = FamilyServer("127.0.0.1", "page")
        assertNull(uncaughtWhenTaken(8766, server::start, server::stop))
    }

    @Test fun isolatedSeatsAndRevocation() {
        val server = FamilyServer("127.0.0.1", "family")
        val pool = Executors.newFixedThreadPool(7)
        server.start()
        try {
            fun scan(): String {
                val qr = server.qr()
                val pixels = IntArray(512 * 512) { if (qr[it].toInt() == 0) 0 else 0xffffff }
                val image = BinaryBitmap(HybridBinarizer(RGBLuminanceSource(512, 512, pixels)))
                return QRCodeReader().decode(image).text
            }
            val original = scan()
            assertEquals(server.url, original)
            fun call(action: String, token: String? = null, origin: String = "http://127.0.0.1:8766",
                     url: String = original, text: String? = null): HttpURLConnection {
                val connection = URL(url + action).openConnection() as HttpURLConnection
                if (action.isNotEmpty()) connection.requestMethod = "POST"
                connection.setRequestProperty("Origin", origin)
                connection.setRequestProperty("X-Hand", "1")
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
            assertEquals(403, call("join", "family=unknown").responseCode)
            val start = CyclicBarrier(7)
            val claims = List(7) { pool.submit<HttpURLConnection> {
                start.await()
                call("join").also { it.responseCode }
            } }.map { it.get() }
            assertEquals(1, claims.count { it.responseCode == 409 })
            val cookies = claims.mapNotNull { it.getHeaderField("Set-Cookie") }
            assertEquals(6, cookies.toSet().size)
            assertTrue(cookies.all { it.contains("HttpOnly") && it.contains("SameSite=Strict") })
            val first = cookies.first().substringBefore(';')
            assertEquals(200, call("join", first).responseCode)
            assertEquals(403, call("deal", first).responseCode)
            fun rename(token: String?, text: String) = call("name", token, text = text).responseCode
            assertEquals(200, rename(first, "Zo\u00eb <b>"))
            assertTrue(call("join", first).inputStream.reader().readText().contains("\"name\":\"Zo\u00eb <b>\""))
            assertEquals(422, rename(first, "x".repeat(100_000)))
            assertEquals(403, rename("family=unknown", "Mallory"))
            assertEquals(403, call("name", first, origin = "https://example.org", text = "Mallory").responseCode)
            assertTrue(server.board().contains("Zo\u00eb <b>"))
            assertFalse(server.board().contains("Mallory"))
            server.play("setup:1000:5:10")
            server.play("deal")
            val hands = cookies.map {
                val response = call("peek", it.substringBefore(';'))
                assertEquals("no-store", response.getHeaderField("Cache-Control"))
                response.inputStream.reader().readText()
            }
            assertEquals(6, hands.toSet().size)
            assertTrue(hands.all { it.length == 11 })
            fun raise(token: String?, origin: String = "http://127.0.0.1:8766", revision: Int = 8) =
                call("act", token, origin).apply {
                    setRequestProperty("X-Revision", "$revision")
                    doOutput = true
                    outputStream.use { it.write("raise:40".toByteArray()) }
                }.responseCode
            val actor = cookies.map { it.substringBefore(';') }.single {
                call("status", it).inputStream.reader().readText().contains("\"turn\":true")
            }
            assertTrue(server.board().contains("\"revision\":8,"))
            assertEquals(403, raise(actor, origin = "https://example.org"))
            assertEquals(403, raise("family=unknown"))
            assertEquals(403, raise(null))
            assertEquals(422, raise((cookies.map { it.substringBefore(';') } - actor).first()))
            assertEquals(409, raise(actor, revision = 7))
            assertEquals(404, (URL(original + "act").openConnection() as HttpURLConnection).responseCode)
            assertTrue(server.board().contains("\"pot\":15,"))
            val taps = CyclicBarrier(7)
            val replies = List(6) { pool.submit<Int> { taps.await(); raise(actor) } }
            val onBoard = pool.submit<Boolean> { taps.await(); server.act("raise:4:40", 8) }.get()
            assertEquals(setOf(if (onBoard) 409 else 200), replies.map { it.get() }.toSet())
            assertTrue(server.board().contains("\"pot\":55,"))
            assertTrue(server.board().contains("\"revision\":9,"))
            assertFalse(server.act("close", 0))
            server.play("close")
            assertNotEquals(original, scan())
            assertEquals(server.url, scan())
            assertEquals(404, call("").responseCode)
            assertEquals(404, call("peek", first).responseCode)
            assertEquals(403, call("join", first, url = server.url).responseCode)
            assertEquals(200, call("join", url = server.url).responseCode)
        } finally {
            server.stop()
            pool.shutdownNow()
        }
    }
}
