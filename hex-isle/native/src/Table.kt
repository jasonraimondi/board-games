package isle

import java.security.SecureRandom
import kotlinx.serialization.json.*

private const val VERSION = 1
/** A phone asks every half second. */
private const val AWAY_AFTER = 5000L
private const val TAPS_KEPT = 8
private val secure = SecureRandom()
/** No letters or digits that look alike, because somebody may have to type the link. */
private const val SIGNS = "abcdefghjkmnpqrstuvwxyz23456789"

fun secret(length: Int) = String(CharArray(length) { SIGNS[secure.nextInt(SIGNS.length)] })

/** A place at the table with a player. With a token it belongs to a phone, and its hand is secret. */
class Seat(var token: String? = null) {
    var lastSeen = Long.MIN_VALUE / 2
    /** The last taps that counted, so that a phone can send one again when it got no answer. */
    val taps = ArrayDeque<String>()

    fun remember(tap: String) {
        taps += tap
        if (taps.size > TAPS_KEPT) taps.removeFirst()
    }
}

/** Another phone that asks for a place which is not free. People at the table let it in. */
class Claim(val token: String, val tap: String, var lastSeen: Long)

enum class Result(val status: Int) { DONE(200), LATE(409), REFUSED(422) }

class Reply(val status: Int, val body: String, val cookie: String? = null)

/** The players' places, their phones and the game. Each viewer gets its own text, and a secret hand is only in the text of its phone. */
class Table(
    saved: String? = null,
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val save: (String) -> Unit = {}
) {
    var code = secret(8)
        private set
    private val seats = sortedMapOf<Int, Seat>()
    private val claims = mutableMapOf<Int, Claim>()
    var isPlaying = false
        private set
    /** Before the start, an island to look at. */
    var game = Game(4)

    init {
        if (saved != null) restore(Json.parseToJsonElement(saved).jsonObject)
    }

    fun state() = buildJsonObject {
        put("version", VERSION)
        put("code", code)
        put("isPlaying", isPlaying)
        putJsonArray("seats") {
            for ((place, seat) in seats) addJsonObject {
                put("place", place)
                put("token", seat.token)
                putJsonArray("taps") { seat.taps.forEach { add(it) } }
            }
        }
        put("game", game.state())
    }.toString()

    private fun restore(found: JsonObject) {
        require(found.getValue("version").jsonPrimitive.int == VERSION)
        code = found.getValue("code").jsonPrimitive.content
        isPlaying = found.getValue("isPlaying").jsonPrimitive.boolean
        for (seat in found.getValue("seats").jsonArray.map { it.jsonObject }) {
            seats[seat.getValue("place").jsonPrimitive.int] = Seat(seat.getValue("token").jsonPrimitive.contentOrNull).apply {
                seat.getValue("taps").jsonArray.mapTo(taps) { it.jsonPrimitive.content }
            }
        }
        game = gameFrom(found.getValue("game").jsonObject)
    }

    private val places get() = seats.keys.toList()
    private fun isSecret(player: Int) = seats.getValue(places[player]).token != null
    private fun isAway(seat: Seat) = seat.token != null && clock() - seat.lastSeen > AWAY_AFTER

    // Commands of the table itself

    @Synchronized fun act(command: String): Result {
        val result = tableCommand(command.split(':'))
        if (result == Result.DONE) save(state())
        return result
    }

    private fun tableCommand(words: List<String>): Result {
        val place = words.getOrNull(1)?.toIntOrNull() ?: -1
        val seat = seats[place]
        val claim = claims[place]
        val done = when (words[0]) {
            "sit" -> !isPlaying && place in 0..3 && seat?.token == null &&
                (if (seat == null) seats.put(place, Seat()) == null else seats.remove(place) != null)
            "start" -> !isPlaying && seats.size >= 3 && begin()
            "new" -> isPlaying && over()
            "let in" -> claim != null && move(place, claim)
            "keep out" -> claims.remove(place) != null
            // Before the start the place is free again. In a game its cards then lie open, so that a dead phone cannot stop the game.
            "without phone" -> seat?.token != null && isAway(seat) && (if (isPlaying) { seat.token = null; true } else seats.remove(place) != null)
            "play" -> return play(words.drop(2), place, isPhone = false)
            else -> false
        }
        return if (done) Result.DONE else Result.REFUSED
    }

    private fun begin(): Boolean {
        game = Game(seats.size, game.lastId)
        isPlaying = true
        return true
    }

    private fun over(): Boolean {
        game = Game(4, game.lastId)
        isPlaying = false
        return true
    }

    private fun move(place: Int, claim: Claim): Boolean {
        claims.remove(place)
        seats[place] = Seat(claim.token).apply { lastSeen = claim.lastSeen }
        return true
    }

    // Commands of a player, from the phone or on the table

    private fun play(words: List<String>, place: Int, isPhone: Boolean): Result {
        val player = places.indexOf(place)
        val id = words.getOrNull(1)?.toIntOrNull()
        if (!isPlaying || player < 0 || id == null) return Result.REFUSED
        val isOpen = isPhone || !isSecret(player)
        val open = game.offer
        fun number(index: Int) = words.getOrNull(index)?.toIntOrNull() ?: -1
        fun cards(index: Int) = words.getOrNull(index)?.split(',')?.mapNotNull { it.toIntOrNull() }?.takeIf { it.size == 5 }
        return when (words[0]) {
            "back" -> when {
                id != game.seven || game.phase != Phase.DISCARD || game.owed[player] == 0 -> Result.LATE
                else -> result(isOpen && cards(2)?.let { game.putBack(player, it) } == true)
            }
            "yes", "no", "counter" -> when {
                id != open?.id -> Result.LATE
                else -> result(when (words[0]) {
                    "no" -> game.refuse(player)
                    "yes" -> isOpen && game.accept(player)
                    else -> isOpen && cards(2)?.let { give -> cards(3)?.let { game.counter(player, give, it) } } == true
                })
            }
            "choose" -> {
                val answer = open?.answers?.find { it.id == id }
                if (answer == null) Result.LATE
                else result(player == game.turn && (isOpen || !answer.isCounter) && game.choose(id))
            }
            "again" -> if (id != game.step) Result.LATE else result(game.phase == Phase.OVER && over())
            else -> when {
                id != game.step -> Result.LATE
                player != game.turn -> Result.REFUSED
                else -> result(when (words[0]) {
                    "roll" -> game.roll()
                    "path" -> game.build(Kind.PATH, number(2))
                    "outpost" -> game.build(Kind.OUTPOST, number(2))
                    "town" -> game.build(Kind.TOWN, number(2))
                    "tile" -> game.moveBandit(number(2))
                    "steal" -> game.steal(number(2))
                    "trade" -> isOpen && number(2) in 0..4 && number(3) in 0..4 && game.trade(number(2), number(3))
                    "offer" -> isOpen && cards(2)?.let { give -> cards(3)?.let { game.offer(give, it) } } == true
                    "buy" -> game.buy()
                    "action" -> isOpen && Action.entries.getOrNull(number(2))?.let(game::play) == true
                    "take" -> isOpen && cards(2)?.let(game::take) == true
                    "seize" -> game.seize(number(2))
                    "withdraw" -> game.withdraw()
                    "end" -> game.endTurn()
                    else -> false
                })
            }
        }
    }

    private fun result(done: Boolean) = if (done) Result.DONE else Result.REFUSED

    // The phones

    /** `tap` names one tap of the player. The same tap may arrive again. */
    @Synchronized fun phone(token: String?, command: String = "", tap: String = ""): Reply {
        val now = clock()
        if (command.isNotEmpty() && tap.length < 8) return Reply(422, "{}")
        claims.values.removeAll { now - it.lastSeen > AWAY_AFTER }
        val (place, seat) = seats.entries.find { token != null && it.value.token == token } ?: return visitor(token, command, tap, now)
        seat.lastSeen = now
        if (command.isEmpty() || tap in seat.taps) return Reply(200, phoneView(place))
        val result = when {
            command != "leave" -> play(command.split(':'), place, isPhone = true)
            isPlaying -> Result.REFUSED
            else -> {
                seats.remove(place)
                save(state())
                return Reply(200, visitorView(null))
            }
        }
        if (result == Result.DONE) {
            seat.remember(tap)
            save(state())
        }
        return Reply(result.status, phoneView(place))
    }

    private fun visitor(token: String?, command: String, tap: String, now: Long): Reply {
        val asked = claims.entries.find { it.value.token == token }?.key
        claims[asked]?.lastSeen = now
        if (command.isEmpty()) return Reply(200, visitorView(asked))
        val place = command.removePrefix("sit:").toIntOrNull() ?: -1
        val seat = seats[place]
        if (place !in 0..3 || isPlaying && seat == null) return Reply(422, visitorView(asked))
        if (seat != null && tap in seat.taps) return Reply(200, phoneView(place), seat.token)
        claims[place]?.let { if (it.tap == tap) return Reply(200, visitorView(place), it.token) }
        claims.remove(asked)
        val fresh = secret(24)
        if (!isPlaying && seat?.token == null) {
            seats[place] = Seat(fresh).apply {
                lastSeen = now
                remember(tap)
            }
            save(state())
            return Reply(200, phoneView(place), fresh)
        }
        if (place in claims) return Reply(409, visitorView(null))
        claims[place] = Claim(fresh, tap, now)
        return Reply(200, visitorView(place), fresh)
    }

    // What each viewer may see

    private fun visitorView(asked: Int?) = buildJsonObject {
        put("isSeated", false)
        put("isPlaying", isPlaying)
        put("asked", asked)
        put("seated", numbers(places))
        put("phones", numbers(seats.filterValues { it.token != null }.keys))
    }.toString()

    @Synchronized fun phoneView(place: Int) = buildJsonObject {
        put("isSeated", true)
        put("place", place)
        everyone()
        if (isPlaying) {
            val me = places.indexOf(place)
            put("me", me)
            // Everybody at the table hears an offer. A counter-offer is only for the player whose turn it is.
            game.offer?.let { put("offer", offerView(it, isWhole = true) { answer -> me == game.turn || me == answer.player }) }
            put("own", own(me))
        }
    }.toString()

    @Synchronized fun boardView(): String {
        claims.values.removeAll { clock() - it.lastSeen > AWAY_AFTER }
        return buildJsonObject {
            everyone()
            put("claims", numbers(claims.keys))
            if (isPlaying) {
                val open = (0 until game.players).filterNot(::isSecret)
                putJsonArray("open") {
                    for (player in 0 until game.players) add(if (player in open) own(player, isOnTable = true) else JsonNull)
                }
                if (game.turn !in open) put("room", spots(game::room))
                game.offer?.let { offer ->
                    put("offer", offerView(offer, open.isNotEmpty()) { game.turn in open || it.player in open })
                }
            }
        }.toString()
    }

    /** What lies open for all: the board, the cards that were played, and how many cards each player holds, but never which. */
    private fun JsonObjectBuilder.everyone() {
        put("isPlaying", isPlaying)
        put("seated", numbers(places))
        put("phones", numbers(seats.filterValues { it.token != null }.keys))
        put("away", numbers(seats.filterValues(::isAway).keys))
        put("terrain", numbers(game.terrain))
        put("numbers", numbers(game.numbers))
        putJsonArray("ports") {
            for ((edge, resource) in game.ports) add(numbers(listOf(edge, resource, Island.tilesAt(edge).single())))
        }
        put("bandit", game.bandit)
        put("paths", pairs(game.paths))
        put("outposts", pairs(game.outposts))
        put("towns", pairs(game.towns))
        put("phase", game.phase.name.lowercase())
        put("step", game.step)
        put("seven", game.seven)
        put("turn", game.turn)
        put("dice", numbers(game.dice))
        if (!isPlaying) return
        put("waiting", numbers(game.waiting()))
        put("holder", game.routeHolder)
        put("guardHolder", game.guardHolder)
        put("stack", game.stack.size)
        put("played", game.played?.ordinal ?: NOBODY)
        put("isActing", game.isActing)
        put("freePaths", game.freePaths)
        put("bounty", game.bounty())
        put("seized", game.seized)
        put("victims", numbers(game.victims()))
        putJsonArray("people") {
            for (player in 0 until game.players) addJsonObject {
                put("points", game.points(player))
                put("cards", game.hands[player].sum())
                put("got", game.gained[player].sum() + (game.changes[player]?.get?.sum() ?: 0))
                put("route", game.route(player))
                put("actions", game.actions[player].size)
                put("guards", game.guards[player])
                put("hiddenPoints", if (game.phase == Phase.OVER) game.hiddenPoints(player) else 0)
                put("owed", game.owed[player])
                put("left", numbers(Kind.entries.map { game.left(player, it) }))
                put("rates", numbers((0..4).map { game.rate(player, it) }))
            }
        }
    }

    /**
     * Everything about one player's hand. For the phone of that player, or for the table when the hand lies open.
     * The table does not point out a card that came from or went to a secret hand.
     */
    private fun own(player: Int, isOnTable: Boolean = false) = buildJsonObject {
        val offer = game.offer
        val change = game.changes[player]?.takeUnless { isOnTable && isSecret(it.with) }
        put("hand", numbers(game.hands[player]))
        put("gained", numbers(change?.let { game.gained[player].more(it.get) } ?: game.gained[player]))
        change?.let {
            putJsonObject("change") {
                put("with", it.with)
                put("give", numbers(it.give))
                put("get", numbers(it.get))
            }
        }
        put("affords", JsonArray((Kind.entries.map { game.canPay(player, it) && game.left(player, it) > 0 } +
            (game.stack.isNotEmpty() && game.hands[player].holds(ACTION_COST))).map(::JsonPrimitive)))
        val held = game.actions[player]
        put("actions", numbers(Action.entries.map { action -> held.count { it == action } }))
        put("total", game.total(player))
        if (player == game.turn) {
            put("fresh", numbers(held.takeLast(game.fresh).map { it.ordinal }))
            put("playable", numbers(Action.entries.filter(game::canPlay).map { it.ordinal }))
            put("canBuy", game.canBuy())
            put("places", spots(game::places))
            put("gives", numbers((0..4).filter(game::canGive)))
            put("gets", numbers(if (game.phase == Phase.BUILD || game.phase == Phase.BOUNTY) (0..4).filter { game.supply(it) > 0 } else emptyList()))
            offer?.let { open -> put("agreeable", numbers(open.answers.filter { it.get != null && game.hands[player].holds(it.get) }.map { it.id })) }
        } else if (offer != null) {
            put("canAccept", game.hands[player].holds(offer.get))
        }
    }

    private fun spots(find: (Kind) -> List<Int>) = buildJsonObject {
        for (kind in Kind.entries) put(kind.name.lowercase(), numbers(find(kind)))
    }

    private fun offerView(offer: Offer, isWhole: Boolean, seesCounter: (Answer) -> Boolean) = buildJsonObject {
        put("id", offer.id)
        if (isWhole) {
            put("give", numbers(offer.give))
            put("get", numbers(offer.get))
        }
        putJsonArray("answers") {
            for (answer in offer.answers) addJsonObject {
                put("id", answer.id)
                put("player", answer.player)
                put("says", if (answer.isCounter) "counter" else if (answer.give != null) "yes" else "no")
                if (answer.isCounter && seesCounter(answer)) {
                    put("give", numbers(answer.give!!))
                    put("get", numbers(answer.get!!))
                }
            }
        }
    }

    companion object {
        /** What the table and the phones need once to draw any island. */
        val LAYOUT = buildJsonObject {
            putJsonArray("tiles") { Island.tiles.forEach { add(numbers(it.toList())) } }
            putJsonArray("corners") { Island.corners.forEach { add(numbers(it.toList())) } }
            putJsonArray("edges") { Island.edges.forEach { add(numbers(it.toList())) } }
            putJsonObject("costs") {
                for (kind in Kind.entries) put(kind.name.lowercase(), numbers(kind.cost))
                put("action", numbers(ACTION_COST))
            }
            putJsonArray("actions") { Action.entries.forEach { add(JsonArray(listOf(JsonPrimitive(it.title), JsonPrimitive(it.text)))) } }
        }.toString()
    }
}
