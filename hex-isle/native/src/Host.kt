package isle

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import java.io.File
import java.net.Inet4Address
import java.net.NetworkInterface
import kotlin.concurrent.thread
import kotlinx.serialization.json.*

/** A code of 512 by 512 gray bytes. */
fun qr(link: String): ByteArray {
    val matrix = QRCodeWriter().encode(link, BarcodeFormat.QR_CODE, 512, 512)
    return ByteArray(matrix.width * matrix.height) { if (matrix[it % matrix.width, it / matrix.width]) 0 else -1 }
}

/** Board's address at home, Wi-Fi first, or null without a network. */
fun homeAddress(): String? = NetworkInterface.getNetworkInterfaces().toList().filter { it.isUp }
    .sortedByDescending { it.name.startsWith("wlan") }
    .flatMap { it.inetAddresses.toList() }.filterIsInstance<Inet4Address>().firstOrNull { it.isSiteLocalAddress }?.hostAddress

/** The table with its file and its server. The table works without the server, and the server follows Board's address. */
class Host(folder: File, private val page: String, private val port: Int = PORT, private val address: () -> String? = ::homeAddress) {
    private val file = SavedFile(folder)
    @Volatile private var unsaved = false
    val table = open()
    private var server: Server? = null
    private var trouble = ""
    @Volatile private var isClosed = false

    private fun open(): Table {
        try {
            file.read()?.let { return Table(it, save = ::save) }
        } catch (_: Exception) {
            file.setAside()
        }
        return Table(save = ::save)
    }

    private fun save(text: String) {
        unsaved = try {
            file.write(text)
            false
        } catch (_: Exception) {
            true
        }
    }

    fun start() {
        thread(name = "HexIslePhones", isDaemon = true) {
            while (!isClosed) {
                follow()
                Thread.sleep(3000)
            }
        }
    }

    @Synchronized internal fun follow() {
        if (isClosed) return
        try {
            val host = address()
            if (host != null && host == server?.host) return
            server?.stop()
            server = null
            trouble = "Phones need Wi-Fi."
            if (host != null) server = Server(host, page, table, port).also { it.start() }
        } catch (_: Throwable) {
            // Whatever goes wrong here, a game with open cards goes on.
            server = null
            trouble = "Phones cannot join now."
        }
    }

    @Synchronized fun link() = server?.link.orEmpty()

    fun view(): String {
        val (link, reason) = synchronized(this) { link() to if (server == null) trouble else "" }
        return JsonObject(Json.parseToJsonElement(table.boardView()).jsonObject + mapOf("link" to JsonPrimitive(link),
            "trouble" to JsonPrimitive(reason), "unsaved" to JsonPrimitive(unsaved))).toString()
    }

    @Synchronized fun stop() {
        isClosed = true
        server?.stop()
        server = null
    }
}
