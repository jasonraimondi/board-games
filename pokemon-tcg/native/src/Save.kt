package pokemon

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import kotlinx.serialization.Serializable

const val ENGINE_VERSION = 11

@Serializable
data class Save(
    val version: Int,
    val code: String,
    /** The decks of [game], also one that was drawn for the computer. */
    val decks: List<String>,
    val names: List<String>,
    val seats: List<SavedSeat>,
    val released: Set<String>,
    val game: SavedGame?,
    val computer: Int? = null,
    val choices: List<String?> = listOf(null, null)
)

@Serializable
data class SavedSeat(val player: Int, val token: String, val accepted: String?)

@Serializable
data class SavedGame(val seed: Long, val answers: List<Answer>, val check: Int)

@Serializable
data class Answer(val ask: Int, val player: Int, val picks: List<String>)

// Not hashCode(): enums hash by identity, so that differs between two runs of the app.
fun State.fingerprint() = toString().hashCode()

class SaveFile(private val file: File) {
    private val draft = File("${file.path}.tmp")

    fun read() = if (file.exists()) file.readText() else null

    fun write(text: String) {
        FileOutputStream(draft).use {
            it.write(text.toByteArray())
            it.fd.sync()
        }
        if (!draft.renameTo(file)) throw IOException("Cannot replace the save")
    }
}
