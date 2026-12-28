package pokemon

import java.io.DataInputStream
import java.io.File
import java.net.ServerSocket
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import kotlinx.serialization.encodeToString
import org.junit.Assert.*

/** Runs the real table.gd on this computer. The socket stands in for TablePlugin, which only exists on Android. */
class LiveTable(private val server: TableServer) {
    private val captures: String? = System.getenv("MATCH_CAPTURES")
    private val socket = ServerSocket(0)
    private val orders = LinkedBlockingQueue<String>()
    private val replies = LinkedBlockingQueue<String>()
    private val log = File.createTempFile("live-table", ".log")

    init { thread(isDaemon = true) { runCatching { serve() } } }

    private val godot = ProcessBuilder(listOfNotNull(System.getenv("GODOT")!!, "--headless".takeIf { captures == null },
        "--path", "../..", "--script", "res://tests/live.gd"))
        .apply { environment()["LIVE_PORT"] = "${socket.localPort}" }
        .redirectErrorStream(true).redirectOutput(log).start()

    private fun serve() = socket.accept().use { client ->
        val input = DataInputStream(client.getInputStream())
        while (true) {
            val words = String(ByteArray(Integer.reverseBytes(input.readInt())).also(input::readFully))
            val rest = words.substringAfter(' ', "")
            val reply = when (words.substringBefore(' ')) {
                "board" -> server.board().toByteArray()
                "act" -> server.act(rest).toString().toByteArray()
                "qr" -> server.qr()
                "decks" -> server.deckList.toByteArray()
                "faces" -> json.encodeToString(BOOK.cards).toByteArray()
                "image" -> picture(rest) ?: byteArrayOf()
                "order" -> orders.poll().orEmpty().toByteArray()
                "done" -> byteArrayOf().also { replies.put(rest) }
                else -> error(words)
            }
            client.getOutputStream().write(java.nio.ByteBuffer.allocate(4 + reply.size)
                .order(java.nio.ByteOrder.LITTLE_ENDIAN).putInt(reply.size).put(reply).array())
        }
    }

    private fun order(text: String): String {
        orders.put(text)
        val reply = replies.poll(30, TimeUnit.SECONDS)
        assertNotNull("No answer from the table to: $text\n${log.readText()}", reply)
        assertFalse("$text: $reply", reply!!.startsWith("!"))
        return reply
    }

    /** Touches the middle of the control or Pokémon that would send [key]. */
    fun tap(key: String) { order("tap $key") }
    fun words() = order("words").split("\n")
    fun words(player: Int) = order("side $player").split("\n")
    fun capture(name: String) { if (captures != null) order("capture $captures/match-$name-table.png") }

    fun assertNoErrors() = log.readText().let { assertFalse(it, "ERROR" in it) }

    fun close() {
        godot.destroy()
        godot.waitFor()
        socket.close()
        log.delete()
    }
}

fun picture(number: String) = File("../../card-images/assets/cards/$number.jpg").takeIf(File::exists)?.readBytes()
