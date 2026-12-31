package isle

import io.ktor.http.*
import io.ktor.server.application.*
import io.ktor.server.cio.*
import io.ktor.server.engine.*
import io.ktor.server.request.*
import io.ktor.server.response.*
import io.ktor.server.routing.*
import io.ktor.utils.io.readRemaining
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.io.readString

const val PORT = 8767
private const val THIRTY_DAYS = 30 * 24 * 60 * 60

/** Serves the phone page and carries each phone's commands to the table. Plain HTTP, for a trusted network at home only. */
class Server(val host: String, page: String, private val table: Table, port: Int = PORT) {
    private val authority = "$host:$port"
    val link get() = "http://$authority/${table.code}/"
    private val wholePage = page.replace("\"LAYOUT\"", Table.LAYOUT)

    /** Ktor also throws a failed start on a thread of its own, where it would close the app. `start` throws it as well. */
    private val scope = CoroutineScope(SupervisorJob() + CoroutineExceptionHandler { _, _ -> })
    private val server = scope.embeddedServer(CIO, host = host, port = port) {
        localRequests(authority)
        routing {
            get("/{code}/") {
                if (call.parameters["code"] != table.code) call.respond(HttpStatusCode.NotFound)
                else call.respondText(wholePage, ContentType.Text.Html)
            }
            post("/{code}/play") {
                val command = call.receiveChannel().readRemaining(256).readString()
                if (call.parameters["code"] != table.code) return@post call.respond(HttpStatusCode.NotFound)
                val reply = table.phone(call.request.cookies["seat"], command, call.request.headers["X-Tap"].orEmpty())
                reply.cookie?.let {
                    call.response.cookies.append(Cookie("seat", it, path = "/${table.code}/", httpOnly = true,
                        maxAge = THIRTY_DAYS, extensions = mapOf("SameSite" to "Strict")))
                }
                call.respondText(reply.body, ContentType.Application.Json, HttpStatusCode.fromValue(reply.status))
            }
        }
    }

    fun start() { server.start(wait = false) }
    fun stop() { server.stop(0, 1000) }
}

/** Refuses pages of other sites that reach for this address from a browser at home. */
private fun Application.localRequests(authority: String) {
    intercept(ApplicationCallPipeline.Plugins) {
        call.response.header("Cache-Control", "no-store")
        call.response.header("Referrer-Policy", "no-referrer")
        call.response.header("X-Frame-Options", "DENY")
        val headers = call.request.headers
        if (headers["Host"] != authority || (call.request.local.method == HttpMethod.Post && headers["Origin"] != "http://$authority")) {
            call.respond(HttpStatusCode.Forbidden)
            finish()
        }
    }
}
