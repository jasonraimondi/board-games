package symbols

import com.google.zxing.BinaryBitmap
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import org.junit.Assert.*
import org.junit.Test
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.ServerSocket
import java.net.URL
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

/** Starts and stops a server while its port is taken. Returns what then reached a thread's handler, which on Android closes the app. */
fun uncaughtWhenTaken(port: Int, start: () -> Unit, stop: () -> Unit): Throwable? {
    val uncaught = LinkedBlockingQueue<Throwable>()
    val before = Thread.getDefaultUncaughtExceptionHandler()
    Thread.setDefaultUncaughtExceptionHandler { _, error -> uncaught += error }
    try {
        ServerSocket(port, 5, InetAddress.getByName("127.0.0.1")).use {
            assertThrows(Exception::class.java) { start() }
            stop()
        }
        return uncaught.poll(2, TimeUnit.SECONDS)
    } finally {
        Thread.setDefaultUncaughtExceptionHandler(before)
    }
}

class ServerTest {
    @Test fun aPortThatIsTaken() {
        val server = SymbolServer("127.0.0.1", "page")
        assertNull(uncaughtWhenTaken(8765, server::start, server::stop))
    }

    @Test fun staleCodeAfterRestart() {
        val first = SymbolServer("127.0.0.1", "old")
        first.start()
        first.stop()
        val next = SymbolServer("127.0.0.1", "new")
        next.start()
        try {
            assertNotEquals(first.url, next.url)
            assertEquals(404, (URL(first.url).openConnection() as HttpURLConnection).responseCode)
        } finally {
            next.stop()
        }
    }

    @Test fun twoBrowsers() {
        val server = SymbolServer("127.0.0.1", "offline page")
        server.start()
        try {
            val qr = server.qr()
            val side = qr.width
            val pixels = IntArray(side * side) { if (qr[it % side, it / side]) 0 else 0xffffff }
            val image = BinaryBitmap(HybridBinarizer(RGBLuminanceSource(side, side, pixels)))
            val url = QRCodeReader().decode(image).text
            assertEquals(server.url, url)

            fun request(path: String, cookie: String? = null, origin: String = "http://127.0.0.1:8765"): HttpURLConnection {
                val c = URL(url + path).openConnection() as HttpURLConnection
                if (path.isNotEmpty()) c.requestMethod = "POST"
                c.setRequestProperty("Origin", origin)
                if (cookie != null) c.setRequestProperty("Cookie", cookie)
                c.readTimeout = 3000
                return c
            }

            val preview = request("")
            assertEquals(200, preview.responseCode)
            assertNull(preview.getHeaderField("Set-Cookie"))
            assertEquals(403, request("join", origin = "https://example.org").responseCode)
            assertEquals(403, request("join", "symbol=wrong").responseCode)
            val a = request("join")
            val b = request("join")
            assertEquals("1", a.inputStream.reader().readText())
            assertEquals("2", b.inputStream.reader().readText())
            val first = a.getHeaderField("Set-Cookie").substringBefore(';')
            val second = b.getHeaderField("Set-Cookie").substringBefore(';')
            assertNotEquals(first, second)
            assertEquals("1", request("join", first).inputStream.reader().readText())
            assertEquals(403, request("peek").responseCode)
            val one = request("peek", first).inputStream.reader().readText()
            val two = request("peek", second).inputStream.reader().readText()
            assertNotEquals(one, two)
            assertEquals(1, one.length)
            assertEquals(1, two.length)
            assertFalse(one.contains(two))
            assertEquals("no-store", a.getHeaderField("Cache-Control"))
            assertEquals(403, request("peek", first, "https://example.org").responseCode)
            assertEquals(403, request("leave", "symbol=wrong").responseCode)
            repeat(4) { assertEquals(200, request("join").responseCode) }
            assertEquals(409, request("join").responseCode)
            assertEquals("2", request("join", second).inputStream.reader().readText())
            assertEquals(204, request("leave", first).responseCode)
            assertEquals(403, request("peek", first).responseCode)
            assertEquals("1", request("join").inputStream.reader().readText())
        } finally {
            server.stop()
        }
    }
}
