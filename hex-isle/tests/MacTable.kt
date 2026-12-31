package isle

import java.io.File
import java.util.Base64
import kotlin.random.Random
import kotlinx.serialization.json.*

/**
 * Runs beside Godot on the Mac in place of the Android plugin: one line in, one line out.
 * `state`, `load`, `bot` and `phone` are for the tests of the table alone, and Board's plugin has nothing like them.
 */
fun main() {
    var host: Host? = null
    var bot = Bot(Random(3))
    val phones = mutableMapOf<Char, Phone>()
    while (true) {
        val line = readlnOrNull() ?: break
        val rest = line.substringAfter(' ', "")
        println(when (line.substringBefore(' ')) {
            // As on Board, a new start reads the file again.
            "open" -> {
                val (folder, port, address) = rest.split('|')
                host?.stop()
                host = Host(File(folder), File("phone/index.html").readText(), port.toInt()) { address.ifEmpty { null } }.also { it.follow() }
                ""
            }
            "layout" -> Table.LAYOUT
            "view" -> host!!.view()
            "act" -> if (host!!.table.act(rest) == Result.DONE) "1" else "0"
            "code" -> Base64.getEncoder().encodeToString(qr(host!!.link()))
            "link" -> host!!.link()
            "state" -> host!!.table.game.state().toString()
            "load" -> {
                val table = host!!.table
                table.game = gameFrom(JsonObject(table.game.state() + Json.parseToJsonElement(rest).jsonObject))
                ""
            }
            // One phone of the test and what it sends, or nothing to only show that it is there.
            "phone" -> phones.getOrPut(rest[0]) { Phone(host!!.table) }.let { phone ->
                phone.table = host!!.table
                if (rest.length > 1) phone.say(rest.substring(2)).status.toString() else phone.look().toString()
            }
            "phones" -> { phones.clear(); "" }
            "seed" -> { bot = Bot(Random(rest.toInt())); "" }
            "bot" -> bot.step(host!!.table.game).let { (player, command) -> "$player $command" }
            else -> error("Unknown: $line")
        })
    }
    host?.stop()
}
