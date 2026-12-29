package `fun`.boardtable.pokemon

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.util.Log
import java.io.File
import java.io.FileNotFoundException
import java.net.Inet4Address
import java.net.NetworkInterface
import kotlinx.serialization.encodeToString
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import pokemon.CardBook
import pokemon.SaveFile
import pokemon.TableServer
import pokemon.json

class TablePlugin(godot: Godot) : GodotPlugin(godot) {
    private var server: TableServer? = null
    private var faces = ""
    private val overlay = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            server?.menuOpen = intent.getBooleanExtra("visible", false)
        }
    }

    override fun getPluginName() = "PokemonTable"

    @UsedByGodot
    fun openTable(page: String, cards: String, decks: String): Boolean = try {
        val book = CardBook(cards, decks)
        faces = json.encodeToString(book.cards)
        server = TableServer(privateAddress(), page, book, image = ::image,
            saveFile = SaveFile(File(activity!!.filesDir, "match.json")))
        server!!.start()
        // Board's menu lies over a running game, so Android may send no pause. The SDK gets this broadcast but does not pass it on.
        activity!!.applicationContext.registerReceiver(overlay, IntentFilter("co.harrishill.action.OVERLAY_VISIBILITY_CHANGED"))
        true
    } catch (e: Exception) {
        Log.e("PokemonTable", "Cannot host table", e)
        server?.stop()
        server = null
        false
    }

    @UsedByGodot
    fun tableQr() = server!!.qr()

    @UsedByGodot
    fun tableBoard() = server!!.board()

    @UsedByGodot
    fun tableAct(command: String) = server!!.act(command)

    @UsedByGodot
    fun menuOpen() = server!!.menuOpen

    @UsedByGodot
    fun deckList() = server!!.deckList

    @UsedByGodot
    fun cardFaces() = faces

    @UsedByGodot
    fun cardImage(number: String) = image(number) ?: byteArrayOf()

    private fun image(number: String) = try {
        activity!!.assets.open("cards/$number.jpg").use { it.readBytes() }
    } catch (_: FileNotFoundException) {
        null
    }

    private fun privateAddress() = NetworkInterface.getNetworkInterfaces().toList()
        .flatMap { it.inetAddresses.toList() }
        .filterIsInstance<Inet4Address>().single { it.isSiteLocalAddress }.hostAddress!!

    override fun onGodotTerminating() {
        server?.stop()
        server = null
    }
}
