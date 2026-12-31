package isle

import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

/** A phone as the table sees it: a cookie, and a new name for each tap. */
class Phone(var table: Table, var token: String? = null) {
    private var taps = 0

    fun say(command: String, tap: String = "$this ${++taps}"): Reply = table.phone(token, command, tap).also { reply -> reply.cookie?.let { token = it } }
    fun look(): JsonObject = Json.parseToJsonElement(table.phone(token).body).jsonObject
    fun sit(place: Int) = apply { assertEquals(200, say("sit:$place").status) }
    fun hand() = look().getValue("own").jsonObject.getValue("hand").toString()
}

class TableTest {
    private var now = 0L
    private var saved = ""
    private val table = Table(clock = { now }, save = { saved = it })
    private fun board(from: Table = table) = Json.parseToJsonElement(from.boardView()).jsonObject
    private fun JsonObject.has(key: String, value: String) = assertEquals(key, value, get(key).toString())

    /** Red, Blue and White with phones, and Purple with open cards. */
    private fun begin(): List<Phone> {
        val phones = (0..2).map { Phone(table).sit(it) }
        assertEquals(Result.DONE, table.act("sit:3"))
        assertEquals(Result.DONE, table.act("start"))
        return phones
    }

    @Test fun aVisitorChoosesAPlace() {
        val phone = Phone(table)
        phone.look().run { has("isSeated", "false"); has("asked", "null"); has("phones", "[]") }
        phone.sit(2)
        phone.look().run { has("isSeated", "true"); has("place", "2"); has("isPlaying", "false") }
        board().run { has("seated", "[2]"); has("phones", "[2]") }
        assertEquals(200, phone.say("leave").status)
        board().has("seated", "[]")
    }
}
