package family

import kotlinx.serialization.json.*

class Reply(val status: Int, val body: String = "", val cookie: String? = null)

class FamilyTable(
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val game: Holdem = Holdem()
) {
    private val seats = Seats()

    val revision get() = game.revision

    fun act(action: String, revision: Int): Boolean {
        val now = clock()
        return game.act(action, revision, seats.reserved.filter { it.present(now) }.map { it.number })
    }

    fun board(): String {
        val now = clock()
        val rules = game.rules ?: Rules()
        val round = game.betting
        val pot = round?.pot ?: 0L
        val reserved = seats.reserved
        return buildJsonObject {
            put("revision", revision)
            put("hand", game.hand)
            put("start", rules.start)
            put("small", rules.small)
            put("big", rules.big)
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
            put("action", game.action)
            put("dealCount", reserved.count { it.present(now) && game.eligible(it.number) })
            if (round != null && round.payouts.isNotEmpty()) {
                put("result", if (round.live.size == 1) "uncontested" else "showdown")
            }
            put("community", strings(game.community))
            putJsonArray("seats") {
                for (seat in reserved) addJsonObject {
                    val n = seat.number
                    val entry = round?.entries?.get(n)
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

    fun phone(action: String, token: String?, hand: Int = -1, request: Int = -1, text: String = ""): Reply {
        val joining = action == "join"
        val seat = seats.identify(token, joining, clock())
            ?: return Reply(if (joining && token == null) 409 else 403)
        val n = seat.number
        if (joining && token == null) game.reserve(n)
        when (action) {
            "join", "status" -> Unit
            "name" -> if (!seat.rename(text)) return Reply(422)
            "leave" -> {
                if (!game.idle || game.hand != hand) return Reply(409)
                game.forget(n)
                seats.leave(seat)
                return Reply(204)
            }
            "peek" -> {
                if (game.hand != hand || !game.playing(n)) return Reply(409)
                return Reply(200, strings(game.peek(n)).toString())
            }
            "show", "decline" -> if (!game.reply(n, hand, request, action == "show")) return Reply(409)
            else -> return Reply(403)
        }
        val view = buildJsonObject {
            put("seat", n)
            put("name", seat.name)
            put("turn", game.betting?.actor == n)
            put("hand", game.hand)
            put("playing", game.playing(n))
            put("idle", game.idle)
            put("request", game.request(n) ?: 0)
            put("shown", game.shown(n).isNotEmpty())
        }
        return Reply(200, view.toString(), if (joining && token == null) seat.token else null)
    }

    private fun mix(amount: Long) = JsonArray(chipMix(amount).map { JsonPrimitive(it) })
    private fun strings(values: List<String>) = JsonArray(values.map { JsonPrimitive(it) })
}
