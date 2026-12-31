package family

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import io.ktor.http.*
import io.ktor.server.cio.*
import io.ktor.server.engine.*
import io.ktor.server.request.*
import io.ktor.server.response.*
import io.ktor.server.routing.*
import io.ktor.utils.io.readRemaining
import kotlinx.io.readString
import symbols.localRequests
import symbols.nonce
import symbols.serverScope

class FamilyServer(host: String, page: String, private var table: FamilyTable = FamilyTable()) {
    private val authority = "$host:8766"
    @Volatile private var code = nonce()
    val url get() = "http://$authority/family/$code/"

    private val server = serverScope().embeddedServer(CIO, host = host, port = 8766) {
        localRequests(authority)
        routing {
            get("/family/{code}/") {
                if (call.parameters["code"] != code) call.respond(HttpStatusCode.NotFound)
                else call.respondText(page, ContentType.Text.Html)
            }
            post("/family/{code}/{action}") {
                val id = call.parameters["code"]
                val headers = call.request.headers
                val text = call.receiveChannel().readRemaining(256).readString()
                val reply = synchronized(this@FamilyServer) {
                    if (id != code) Reply(404)
                    else table.phone(call.parameters["action"].orEmpty(), call.request.cookies["family"],
                        headers["X-Hand"]?.toIntOrNull() ?: -1, headers["X-Request"]?.toIntOrNull() ?: -1, text,
                        headers["X-Revision"]?.toIntOrNull() ?: -1)
                }
                val path = "/family/$id/"
                reply.cookie?.let {
                    call.response.cookies.append(Cookie("family", it, path = path, httpOnly = true,
                        extensions = mapOf("SameSite" to "Strict")))
                }
                if (reply.status == 204) {
                    call.response.cookies.append(Cookie("family", "", path = path, httpOnly = true,
                        maxAge = 0, expires = io.ktor.util.date.GMTDate(0)))
                }
                if (reply.status == 200) call.respondText(reply.body, ContentType.Application.Json)
                else call.respond(HttpStatusCode.fromValue(reply.status))
            }
        }
    }

    @Synchronized fun board() = table.board()

    @Synchronized fun act(action: String, revision: Int): Boolean {
        if (action != "close") return table.act(action, revision)
        if (table.revision != revision) return false
        code = nonce()
        table = FamilyTable(game = Holdem(revision + 1))
        return true
    }

    fun qr(): ByteArray {
        val matrix = QRCodeWriter().encode(url, BarcodeFormat.QR_CODE, 512, 512)
        return ByteArray(matrix.width * matrix.height) { if (matrix[it % matrix.width, it / matrix.width]) 0 else -1 }
    }

    fun start() { server.start(wait = false) }
    fun stop() { server.stop(0, 1000) }
}
