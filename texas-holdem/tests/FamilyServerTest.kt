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

fun FamilyServer.play(command: String) {
    val revision = Json.parseToJsonElement(board()).jsonObject.getValue("revision").jsonPrimitive.int
    assertTrue(command, act(command, revision))
}

class FamilyServerTest {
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
                     url: String = original): HttpURLConnection {
                val connection = URL(url + action).openConnection() as HttpURLConnection
                if (action.isNotEmpty()) connection.requestMethod = "POST"
                connection.setRequestProperty("Origin", origin)
                connection.setRequestProperty("X-Hand", "1")
                if (token != null) connection.setRequestProperty("Cookie", token)
                connection.readTimeout = 3000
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
            server.play("setup:1000:5:10")
            server.play("deal")
            val hands = cookies.map {
                val response = call("peek", it.substringBefore(';'))
                assertEquals("no-store", response.getHeaderField("Cache-Control"))
                response.inputStream.reader().readText()
            }
            assertEquals(6, hands.toSet().size)
            assertTrue(hands.all { it.length == 11 })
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
