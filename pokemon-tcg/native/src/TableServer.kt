package pokemon

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import io.ktor.http.*
import io.ktor.server.application.*
import io.ktor.server.cio.*
import io.ktor.server.engine.*
import io.ktor.server.request.*
import io.ktor.server.response.*
import io.ktor.server.routing.*
import io.ktor.utils.io.readRemaining
import java.io.IOException
import java.util.concurrent.Executors
import kotlinx.io.readString
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString

class TableServer(
    host: String,
    page: String,
    private val book: CardBook,
    port: Int = 8767,
    image: (String) -> ByteArray? = { null },
    private val saveFile: SaveFile? = null,
    private val newMatch: (Save?) -> Match = { Match(book, saved = it) }
) {
    private val authority = "$host:$port"
    @Volatile private var match = open()
    private var kept: Save? = null
    private val faces = json.encodeToString(book.cards)
    private val deckList = json.encodeToString(book.deckViews())
    private val thinker = Executors.newSingleThreadExecutor()
    private var thinking = false
    @Volatile var menuOpen = false
    val url get() = "http://$authority/table/${match.code}/"

    private val server = embeddedServer(CIO, host = host, port = port) {
        localRequests(authority)
        routing {
            get("/cards.json") {
                call.response.header("Cache-Control", "no-store")
                call.respondText(faces, ContentType.Application.Json)
            }
            get("/decks.json") {
                call.response.header("Cache-Control", "no-store")
                call.respondText(deckList, ContentType.Application.Json)
            }
            get("/cards/{file}") {
                val number = call.parameters["file"].orEmpty().removeSuffix(".jpg")
                val bytes = if (number in book.cards) image(number) else null
                call.response.header("Cache-Control", if (bytes == null) "no-store" else "public, max-age=31536000, immutable")
                if (bytes == null) call.respond(HttpStatusCode.NotFound)
                else call.respondBytes(bytes, ContentType.Image.JPEG)
            }
            get("/table/{code}/") {
                call.response.header("Cache-Control", "no-store")
                if (call.parameters["code"] != match.code) call.respond(HttpStatusCode.NotFound)
                else call.respondText(page, ContentType.Text.Html)
            }
            post("/table/{code}/{action}") {
                call.response.header("Cache-Control", "no-store")
                val id = call.parameters["code"]
                val text = call.receiveChannel().readRemaining(256).readString()
                val reply = synchronized(this@TableServer) {
                    if (id != match.code) Reply(404)
                    else match.phone(call.parameters["action"].orEmpty(), call.request.cookies["seat"], text).also { keep() }
                }
                reply.cookie?.let {
                    call.response.cookies.append(Cookie("seat", it, path = "/table/$id/", httpOnly = true,
                        extensions = mapOf("SameSite" to "Strict")))
                }
                if (reply.status == 200) call.respondText(reply.body, ContentType.Application.Json)
                else call.respond(HttpStatusCode.fromValue(reply.status))
            }
        }
    }

    init { keep() }

    private fun open(): Match = try {
        newMatch(saveFile?.read()?.let { json.decodeFromString<Save>(it) })
    } catch (_: Exception) {
        // The exception quotes the save, which holds the seed and the seat tokens, so it is not logged.
        newMatch(null).apply { notice = Notice.Damaged }
    }

    private fun keep() {
        val save = match.save()
        if (saveFile == null || save == kept) return
        try {
            saveFile.write(json.encodeToString(save))
            kept = save
            if (match.notice == Notice.Unsaved) match.notice = null
        } catch (_: IOException) {
            match.notice = Notice.Unsaved
        }
    }

    @Synchronized fun board() = match.board()

    @Synchronized fun act(command: String): Boolean {
        if (command == "think") return think()
        if (command != "close") return match.act(command).also { keep() }
        match = newMatch(null)
        keep()
        return true
    }

    private fun think(): Boolean {
        if (thinking) return false
        val asked = match
        val thought = asked.thought() ?: return false
        thinking = true
        thinker.execute {
            val answer = thought()
            synchronized(this) {
                thinking = false
                if (!menuOpen && match === asked && match.answerForComputer(answer)) keep()
            }
        }
        return true
    }

    fun qr(): ByteArray {
        val matrix = QRCodeWriter().encode(url, BarcodeFormat.QR_CODE, 512, 512)
        return ByteArray(matrix.width * matrix.height) { if (matrix[it % matrix.width, it / matrix.width]) 0 else -1 }
    }

    fun start() { server.start(wait = false) }
    fun stop() {
        thinker.shutdown()
        server.stop(0, 1000)
    }
}

private fun Application.localRequests(authority: String) {
    intercept(ApplicationCallPipeline.Plugins) {
        call.response.header("Referrer-Policy", "no-referrer")
        call.response.header("X-Frame-Options", "DENY")
        val headers = call.request.headers
        if (headers["Host"] != authority ||
            (call.request.local.method == HttpMethod.Post && headers["Origin"] != "http://$authority")) {
            call.respond(HttpStatusCode.Forbidden)
            finish()
        }
    }
}
