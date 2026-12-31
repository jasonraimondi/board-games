package symbols

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import io.ktor.http.*
import io.ktor.server.application.*
import io.ktor.server.cio.*
import io.ktor.server.engine.*
import io.ktor.server.response.*
import io.ktor.server.routing.*
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob

fun Application.localRequests(authority: String) {
    intercept(ApplicationCallPipeline.Plugins) {
        call.response.header("Cache-Control", "no-store")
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

/** Ktor also throws a failed start on a thread of its own, where it would close the app. `start` throws it as well. */
fun serverScope() = CoroutineScope(SupervisorJob() + CoroutineExceptionHandler { _, _ -> })

class SymbolServer(host: String, page: String) {
    private val authority = "$host:8765"
    private val path = "/${nonce()}/"
    val url = "http://$authority$path"
    private val table = Table()
    private val server = serverScope().embeddedServer(CIO, host = host, port = 8765) {
        localRequests(authority)
        routing {
            get(path) { call.respondText(page, ContentType.Text.Html) }
            post(path + "join") {
                val token = call.request.cookies["symbol"]
                val seat = table.join(token)
                when {
                    seat != null -> {
                        call.response.cookies.append(Cookie("symbol", seat.token, path = path,
                            httpOnly = true, extensions = mapOf("SameSite" to "Strict")))
                        call.respondText(seat.number.toString())
                    }
                    token == null -> call.respond(HttpStatusCode.Conflict)
                    else -> call.respond(HttpStatusCode.Forbidden)
                }
            }
            post(path + "leave") {
                val token = call.request.cookies["symbol"]
                if (token == null || !table.leave(token)) {
                    call.respond(HttpStatusCode.Forbidden)
                } else {
                    call.response.cookies.append(Cookie("symbol", "", path = path, httpOnly = true,
                        maxAge = 0, expires = io.ktor.util.date.GMTDate(0)))
                    call.respond(HttpStatusCode.NoContent)
                }
            }
            post(path + "peek") {
                val seat = call.request.cookies["symbol"]?.let { table.join(it) }
                if (seat == null) call.respond(HttpStatusCode.Forbidden)
                else call.respondText(seat.symbol)
            }
        }
    }

    fun numbers() = table.numbers()
    fun qr() = QRCodeWriter().encode(url, BarcodeFormat.QR_CODE, 512, 512)
    fun start() { server.start(wait = false) }
    fun stop() { server.stop(0, 1000) }
}
