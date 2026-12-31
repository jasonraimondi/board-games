package isle

import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/** What the table in Godot can ask. Nothing here returns a secret hand. */
class HexPlugin(godot: Godot) : GodotPlugin(godot) {
    private var host: Host? = null

    override fun getPluginName() = "HexIsle"

    @UsedByGodot
    fun open(page: String) {
        host = Host(requireNotNull(activity).filesDir, page).also { it.start() }
    }

    @UsedByGodot
    fun layout() = Table.LAYOUT

    @UsedByGodot
    fun view() = host!!.view()

    @UsedByGodot
    fun act(command: String) = host!!.table.act(command) == Result.DONE

    @UsedByGodot
    fun code() = qr(host!!.link())

    override fun onGodotTerminating() {
        host?.stop()
        host = null
    }
}
