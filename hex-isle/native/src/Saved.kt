package isle

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import kotlinx.serialization.json.*

fun numbers(values: Iterable<Int>) = JsonArray(values.map { JsonPrimitive(it) })
fun pairs(values: Map<Int, Int>) = JsonArray(values.map { (key, value) -> numbers(listOf(key, value)) })
fun lists(values: List<Cards>) = JsonArray(values.map(::numbers))
private fun ordinals(values: List<Action>) = numbers(values.map { it.ordinal })

private val JsonElement.whole get() = jsonPrimitive.int
private val JsonElement.wholes get() = jsonArray.map { it.whole }
private fun JsonObject.whole(key: String) = getValue(key).whole
private fun JsonObject.wholes(key: String) = getValue(key).wholes
private fun JsonObject.each(key: String) = getValue(key).jsonArray
private fun JsonObject.map(key: String) = each(key).associate { it.wholes.let { (one, two) -> one to two } }

/** The whole game with every hand: only for the file on Board and for tests. */
fun Game.state() = buildJsonObject {
    put("players", players)
    put("lastId", lastId)
    put("terrain", numbers(terrain))
    put("bandit", bandit)
    put("numbers", numbers(numbers))
    put("ports", pairs(ports))
    put("hands", lists(hands))
    put("paths", pairs(paths))
    put("outposts", pairs(outposts))
    put("towns", pairs(towns))
    put("phase", phase.name)
    put("first", first)
    put("turn", turn)
    put("placed", placed)
    put("lastOutpost", lastOutpost)
    put("dice", numbers(dice))
    put("gained", lists(gained))
    put("owed", numbers(owed))
    put("changes", JsonArray(changes.map { it?.let { change -> JsonArray(listOf(JsonPrimitive(change.with), numbers(change.give), numbers(change.get))) } ?: JsonNull }))
    put("routeHolder", routeHolder)
    put("step", step)
    put("seven", seven)
    putJsonObject("actions") {
        put("stack", ordinals(stack))
        put("held", JsonArray(actions.map(::ordinals)))
        put("fresh", fresh)
        put("played", played?.ordinal)
        put("isActing", isActing)
        put("freePaths", freePaths)
        put("seized", seized)
        put("guards", numbers(guards))
        put("guardHolder", guardHolder)
    }
    offer?.let { open ->
        putJsonObject("offer") {
            put("id", open.id)
            put("give", numbers(open.give))
            put("get", numbers(open.get))
            putJsonArray("answers") {
                for (answer in open.answers) addJsonObject {
                    put("id", answer.id)
                    put("player", answer.player)
                    answer.give?.let { put("give", numbers(it)) }
                    answer.get?.let { put("get", numbers(it)) }
                    put("isCounter", answer.isCounter)
                }
            }
        }
    }
}

fun gameFrom(saved: JsonObject) = Game(saved.whole("players")).apply {
    terrain = saved.wholes("terrain")
    bandit = saved.whole("bandit")
    numbers = saved.wholes("numbers")
    ports = saved.map("ports")
    saved.each("hands").forEachIndexed { player, hand -> hands[player] = hand.wholes }
    paths += saved.map("paths")
    outposts += saved.map("outposts")
    towns += saved.map("towns")
    phase = Phase.valueOf(saved.getValue("phase").jsonPrimitive.content)
    first = saved.whole("first")
    turn = saved.whole("turn")
    placed = saved.whole("placed")
    lastOutpost = saved.whole("lastOutpost")
    dice = saved.wholes("dice")
    saved.each("gained").forEachIndexed { player, cards -> gained[player] = cards.wholes }
    saved.wholes("owed").forEachIndexed { player, count -> owed[player] = count }
    saved.each("changes").forEachIndexed { player, change ->
        changes[player] = if (change is JsonNull) null else change.jsonArray.let { Change(it[0].whole, it[1].wholes, it[2].wholes) }
    }
    routeHolder = saved.whole("routeHolder")
    step = saved.whole("step")
    seven = saved.whole("seven")
    lastId = saved.whole("lastId")
    // A game from before the action cards goes on with a full stack.
    saved["actions"]?.jsonObject?.let { cards ->
        stack = cards.wholes("stack").map(Action.entries::get)
        cards.each("held").forEachIndexed { player, held -> actions[player] = held.wholes.map(Action.entries::get) }
        fresh = cards.whole("fresh")
        played = cards.getValue("played").jsonPrimitive.intOrNull?.let(Action.entries::get)
        isActing = cards.getValue("isActing").jsonPrimitive.boolean
        freePaths = cards.whole("freePaths")
        seized = cards.whole("seized")
        cards.wholes("guards").forEachIndexed { player, count -> guards[player] = count }
        guardHolder = cards.whole("guardHolder")
    }
    offer = saved["offer"]?.jsonObject?.let { open ->
        Offer(open.whole("id"), open.wholes("give"), open.wholes("get"), open.each("answers").map { it.jsonObject }.map {
            Answer(it.whole("id"), it.whole("player"), it["give"]?.wholes, it["get"]?.wholes, it.getValue("isCounter").jsonPrimitive.boolean)
        })
    }
}

/** The one file with the table. It is not the file of the version without phones, which stays where it is, unread. */
class SavedFile(folder: File) {
    private val file = File(folder, "table.json")

    fun read() = if (file.exists()) file.readText() else null

    /** Board can lose power at any time, so the old file stays whole until the new one is. */
    fun write(text: String) {
        val next = File(file.path + ".new")
        FileOutputStream(next).use {
            it.write(text.toByteArray())
            it.fd.sync()
        }
        if (!next.renameTo(file)) throw IOException("Cannot replace ${file.name}")
    }

    fun setAside() { file.renameTo(File(file.path + ".unreadable")) }
}
