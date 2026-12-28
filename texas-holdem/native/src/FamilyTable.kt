package family

import kotlinx.serialization.json.*

class Reply(val status: Int, val body: String = "", val cookie: String? = null)

private const val LONGEST_POLL = 2000L
private val PHONE_MOVES = setOf("fold", "check", "call", "bet", "raise", "allin", "refill", "sitout", "out")

class FamilyTable(
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val game: Holdem = Holdem()
) {
    private val seats = Seats()
    private val removedNames = mutableMapOf<Int, String>()
    private var polled = clock()

    val revision get() = game.revision

    fun act(action: String, revision: Int): Boolean {
        tick()
        if (action.startsWith("remove:")) return remove(action.substringAfter(':').toIntOrNull(), revision)
        val now = clock()
        return game.act(action, revision, seats.reserved.filter { game.night != null || it.present(now) }.map { it.number })
    }

    private fun tick() {
        val now = clock()
        if (now - polled <= LONGEST_POLL) game.elapse(now - polled)
        polled = now
    }

    private fun remove(number: Int?, revision: Int): Boolean {
        val seat = seats.reserved.find { it.number == number } ?: return false
        if (revision != game.revision) return false
        if (game.playing(seat.number) || game.night != null) removedNames[seat.number] = seat.name
        game.remove(seat.number)
        seats.remove(seat)
        return true
    }

    fun board(): String {
        tick()
        val now = clock()
        val rules = game.rules ?: Rules()
        val round = game.betting
        val pot = round?.pot ?: 0L
        val reserved = seats.reserved
        return buildJsonObject {
            put("revision", revision)
            put("hand", game.hand)
            put("start", rules.start)
            put("small", game.blinds.small)
            put("big", game.blinds.big)
            put("button", round?.button ?: 0)
            put("smallBlind", round?.smallBlind ?: 0)
            put("bigBlind", round?.bigBlind ?: 0)
            put("actor", round?.actor ?: 0)
            put("call", round?.call ?: 0L)
            put("minTo", round?.minTo ?: 0L)
            put("maxTo", round?.maxTo ?: 0L)
            put("choices", strings(round?.choices.orEmpty()))
            put("pot", pot)
            put("potMix", mix(pot))
            putJsonArray("payouts") {
                for (potResult in round?.payouts.orEmpty()) addJsonObject {
                    put("amount", potResult.amount)
                    putJsonArray("awards") {
                        for ((seat, amount) in potResult.awards) addJsonObject {
                            put("seat", seat)
                            put("amount", amount)
                        }
                    }
                }
            }
            put("winners", winners(onBoard = true))
            put("action", game.action)
            put("dealCount", reserved.count { (game.night != null || it.present(now)) && game.eligible(it.number) })
            if (round != null && round.payouts.isNotEmpty()) {
                put("result", if (round.live.size == 1) "uncontested" else "showdown")
            }
            put("community", strings(game.community))
            game.night?.let { put("night", nightView(it)) }
            putJsonArray("seats") {
                for (seat in reserved) addJsonObject {
                    val n = seat.number
                    val entry = if (game.playing(n)) round?.entries?.get(n) else null
                    val stack = game.stacks.getValue(n)
                    put("number", n)
                    put("name", seat.name)
                    put("stack", stack)
                    put("mix", mix(stack))
                    put("street", entry?.street ?: 0L)
                    put("total", entry?.total ?: 0L)
                    put("refund", entry?.refund ?: 0L)
                    put("folded", entry?.folded ?: false)
                    put("sittingOut", n in game.sittingOut)
                    put("canShow", game.canShow(n))
                    put("present", seat.present(now))
                    put("playing", game.playing(n))
                    put("pending", game.request(n) != null)
                    put("shown", strings(game.shown(n)))
                }
            }
        }.toString()
    }

    fun phone(action: String, token: String?, hand: Int = -1, request: Int = -1, text: String = "", revision: Int = -1): Reply {
        val joining = action == "join"
        val removed = seats.wasRemoved(token)
        if (removed && !joining) return Reply(410)
        val newcomer = joining && (token == null || removed)
        if (newcomer && game.night?.started == true) return Reply(423)
        val seat = seats.identify(token.takeUnless { removed }, joining, clock())
            ?: return Reply(if (newcomer) 409 else 403)
        val n = seat.number
        if (newcomer) game.reserve(n)
        when (action) {
            "join", "status" -> Unit
            "name" -> if (!seat.rename(text)) return Reply(422)
            "leave" -> {
                if (!game.idle || game.hand != hand) return Reply(409)
                if (game.night != null) removedNames[n] = seat.name
                game.remove(n)
                seats.leave(seat)
                return Reply(204)
            }
            "peek" -> {
                if (game.hand != hand || !game.playing(n)) return Reply(409)
                return Reply(200, strings(game.peek(n)).toString())
            }
            "show", "decline" -> if (!game.reply(n, hand, request, action == "show")) return Reply(409)
            "act" -> {
                val refusal = move(seat, text, revision)
                if (refusal != null) return Reply(refusal)
            }
            else -> return Reply(403)
        }
        val round = game.betting
        val acting = round?.actor == n
        val view = buildJsonObject {
            put("seat", n)
            put("name", seat.name)
            put("revision", this@FamilyTable.revision)
            put("turn", acting)
            put("choices", strings(if (acting) round!!.choices else game.chipChoices(n)))
            put("stack", game.stacks.getValue(n))
            put("street", if (game.playing(n)) round!!.entries.getValue(n).street else 0L)
            put("call", if (acting) round!!.call else 0L)
            put("minTo", if (acting) round!!.minTo else 0L)
            put("maxTo", if (acting) round!!.maxTo else 0L)
            put("pot", round?.pot ?: 0L)
            put("small", game.blinds.small)
            put("big", game.blinds.big)
            put("start", (game.rules ?: Rules()).start)
            put("community", strings(game.community))
            put("hand", game.hand)
            put("playing", game.playing(n))
            put("idle", game.idle)
            put("winners", if (game.playing(n)) winners(onBoard = false) else JsonArray(emptyList()))
            put("request", game.request(n) ?: 0)
            put("shown", game.shown(n).isNotEmpty())
            game.night?.let { night ->
                val place = night.places.find { it.seat == n }
                put("night", night.started)
                put("asking", n in night.asking)
                put("out", place?.out ?: false)
                put("place", place?.place ?: 0)
                put("tied", place?.tied ?: false)
                put("over", game.action == "over")
            }
        }
        return Reply(200, view.toString(), if (newcomer) seat.token else null)
    }

    private fun move(seat: Seat, text: String, expected: Int): Int? {
        val parts = text.split(':', limit = 2)
        if (parts[0] !in PHONE_MOVES) return 403
        val sent = expected to text
        if (seat.accepted == sent) return null
        if (expected != revision) return 409
        val command = (listOf(parts[0], seat.number) + parts.drop(1)).joinToString(":")
        if (!act(command, expected)) return 422
        seat.accepted = sent
        return null
    }

    private fun nightView(night: Night) = buildJsonObject {
        put("started", night.started)
        put("over", night.over)
        put("raised", night.raised)
        put("next", JsonArray(night.next?.let { listOf(JsonPrimitive(it.small), JsonPrimitive(it.big)) }.orEmpty()))
        put("wait", night.minutesLeft)
        put("asking", JsonArray(night.asking.sorted().map { JsonPrimitive(it) }))
        putJsonArray("places") {
            for (place in night.places) addJsonObject {
                put("seat", place.seat)
                put("name", nameOf(place.seat))
                put("place", place.place)
                put("tied", place.tied)
                put("chips", place.chips)
                put("out", place.out)
            }
        }
    }

    private fun nameOf(n: Int) = seats.reserved.find { it.number == n }?.name ?: removedNames.getValue(n)

    private fun winners(onBoard: Boolean) = buildJsonArray {
        val round = game.betting ?: return@buildJsonArray
        for ((n, amount) in round.winnings) addJsonObject {
            put("seat", n)
            put("name", if (game.playing(n)) seats.reserved.first { it.number == n }.name else removedNames.getValue(n))
            put("amount", amount)
            put("main", n in round.payouts.first().awards)
            if (onBoard) {
                val best = game.winningHand(n)
                put("hand", best?.name.orEmpty())
                put("best", strings(best?.cards.orEmpty()))
            }
        }
    }

    private fun mix(amount: Long) = JsonArray(chipMix(amount).map { JsonPrimitive(it) })
    private fun strings(values: List<String>) = JsonArray(values.map { JsonPrimitive(it) })
}
