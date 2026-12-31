package isle

import kotlin.random.Random

const val WASTELAND = -1
const val ANY = -1
const val NOBODY = -1
const val SUPPLY = 19
const val HAND_LIMIT = 7
const val ROUTE_LENGTH = 5
const val GOAL = 10

/** How many of wood, brick, wool, grain and ore. */
typealias Cards = List<Int>

val NO_CARDS: Cards = List(5) { 0 }
fun Cards.more(other: Cards): Cards = zip(other) { a, b -> a + b }
fun Cards.less(other: Cards): Cards = zip(other) { a, b -> a - b }
fun Cards.holds(other: Cards) = less(other).all { it >= 0 }
fun only(resource: Int, count: Int): Cards = List(5) { if (it == resource) count else 0 }

enum class Kind(val cost: Cards, val stock: Int) {
    PATH(listOf(1, 1, 0, 0, 0), 15),
    OUTPOST(listOf(1, 1, 1, 1, 0), 5),
    TOWN(listOf(0, 0, 0, 2, 3), 4)
}

/** OUTPOST and PATH are the start round. */
enum class Phase { OUTPOST, PATH, ROLL, DISCARD, BANDIT, STEAL, BUILD, OVER }

/** What one player says to an offer: the cards that this player would give and get, or null for no. */
data class Answer(val id: Int, val player: Int, val give: Cards?, val get: Cards?, val isCounter: Boolean)

/** What the player whose turn it is would give and get. */
data class Offer(val id: Int, val give: Cards, val get: Cards, val answers: List<Answer> = emptyList())

/** Cards that changed hands between two players, as one of them sees it. */
data class Change(val with: Int, val give: Cards, val get: Cards)

/**
 * The rules of RULES.md. Players are numbered clockwise from 0.
 *
 * Every step of the turn has a number, and so has every offer, answer and seven. A command names the number it was made for,
 * so the first of two taps counts and the other comes too late.
 */
class Game(val players: Int, var lastId: Int = 0, private val random: Random = Random.Default) {
    /** A resource or WASTELAND for each tile. */
    var terrain = (listOf(4, 3, 4, 4, 3).flatMapIndexed { resource, count -> List(count) { resource } } + WASTELAND).shuffled(random)
    var bandit = terrain.indexOf(WASTELAND)
    var numbers = spreadNumbers()
    /** Edge to resource, or to ANY. */
    var ports = PORT_STEPS.map { Island.coast[it] }.zip(listOf(0, 1, 2, 3, 4, ANY, ANY, ANY, ANY).shuffled(random)).toMap()
    val hands = MutableList(players) { NO_CARDS }
    /** Edge to player, and corner to player. */
    val paths = mutableMapOf<Int, Int>()
    val outposts = mutableMapOf<Int, Int>()
    val towns = mutableMapOf<Int, Int>()
    var phase = Phase.OUTPOST
    var first = random.nextInt(players)
    var turn = first
    /** How many outposts the start round has placed. */
    var placed = 0
    var lastOutpost = 0
    var dice = emptyList<Int>()
    /** What each player got from the last roll. */
    val gained = MutableList(players) { NO_CARDS }
    /** How many cards each player still has to put back after a 7. */
    val owed = MutableList(players) { 0 }
    val changes = MutableList<Change?>(players) { null }
    var routeHolder = NOBODY
    var offer: Offer? = null
    var step = ++lastId
    var seven = 0

    private fun spreadNumbers(): List<Int> {
        while (true) {
            val spread = NUMBERS.shuffled(random).toMutableList().apply { add(bandit, 0) }
            val strongTouch = Island.edges.indices.any { edge -> Island.tilesAt(edge).count { spread[it] in STRONG } == 2 }
            if (!strongTouch) return spread
        }
    }

    fun ownerOf(corner: Int) = outposts[corner] ?: towns[corner] ?: NOBODY
    fun laid(kind: Kind) = when (kind) { Kind.PATH -> paths; Kind.OUTPOST -> outposts; Kind.TOWN -> towns }
    fun left(player: Int, kind: Kind) = kind.stock - laid(kind).values.count { it == player }
    fun points(player: Int) = outposts.values.count { it == player } + 2 * towns.values.count { it == player } +
        if (routeHolder == player) 2 else 0
    fun supply(resource: Int) = SUPPLY - hands.sumOf { it[resource] }
    fun canPay(player: Int, kind: Kind) = hands[player].holds(kind.cost)

    /** The players the table waits for. */
    fun waiting(): List<Int> {
        val open = offer
        return when {
            phase == Phase.DISCARD -> owed.indices.filter { owed[it] > 0 }
            phase == Phase.OVER -> emptyList()
            open != null && open.answers.size < players - 1 ->
                (0 until players).filter { player -> player != turn && open.answers.none { it.player == player } }
            else -> listOf(turn)
        }
    }

    /** Where the board lets the player whose turn it is build this now, paid for or not. */
    fun room(kind: Kind): List<Int> = when {
        phase == Phase.OUTPOST -> if (kind == Kind.OUTPOST) Island.corners.indices.filter(::hasRoom) else emptyList()
        phase == Phase.PATH -> if (kind == Kind.PATH) Island.cornerEdges[lastOutpost].filter { it !in paths } else emptyList()
        phase != Phase.BUILD || left(turn, kind) == 0 -> emptyList()
        kind == Kind.PATH -> Island.edges.indices.filter { it !in paths && Island.edges[it].toList().any(::leadsOn) }
        kind == Kind.OUTPOST -> Island.corners.indices.filter { hasRoom(it) && hasPath(it) }
        else -> outposts.keys.filter { outposts[it] == turn }
    }

    /** Where the player whose turn it is can build this now. */
    fun places(kind: Kind) = if (phase == Phase.BUILD && !canPay(turn, kind)) emptyList() else room(kind)

    private fun hasRoom(corner: Int) = ownerOf(corner) == NOBODY && Island.neighbors(corner).all { ownerOf(it) == NOBODY }
    private fun hasPath(corner: Int) = Island.cornerEdges[corner].any { paths[it] == turn }
    private fun leadsOn(corner: Int) = ownerOf(corner) == turn || ownerOf(corner) == NOBODY && hasPath(corner)

    /** Every step of the turn takes back an open offer, so the cards in it are still there when somebody agrees. */
    private fun goOn(next: Phase = phase): Boolean {
        phase = next
        offer = null
        step = ++lastId
        return true
    }

    fun build(kind: Kind, place: Int): Boolean {
        if (place !in places(kind)) return false
        val isStart = phase != Phase.BUILD
        val held = if (routeHolder == NOBODY) 0 else route(routeHolder)
        if (!isStart) hands[turn] = hands[turn].less(kind.cost)
        if (kind == Kind.TOWN) outposts.remove(place)
        laid(kind)[place] = turn
        if (isStart) return goOnWithStart(kind, place)
        awardRoute(held)
        return goOn(winOr(Phase.BUILD))
    }

    private fun goOnWithStart(kind: Kind, place: Int): Boolean {
        if (kind == Kind.OUTPOST) {
            lastOutpost = place
            placed++
            if (placed > players) {
                for (tile in Island.cornerTiles[place]) if (terrain[tile] != WASTELAND) hands[turn] = hands[turn].more(only(terrain[tile], 1))
            }
            return goOn(Phase.PATH)
        }
        if (placed == players * 2) return goOn(Phase.ROLL)
        turn = (first + if (placed < players) placed else 2 * players - 1 - placed) % players
        return goOn(Phase.OUTPOST)
    }

    fun roll(one: Int = random.nextInt(1, 7), two: Int = random.nextInt(1, 7)): Boolean {
        if (phase != Phase.ROLL) return false
        dice = listOf(one, two)
        if (one + two != 7) {
            harvest(one + two)
            return goOn(Phase.BUILD)
        }
        for (player in owed.indices) owed[player] = hands[player].sum().let { if (it > HAND_LIMIT) it / 2 else 0 }
        seven = ++lastId
        return goOn(if (owed.any { it > 0 }) Phase.DISCARD else Phase.BANDIT)
    }

    private fun harvest(number: Int) {
        val due = MutableList(players) { NO_CARDS }
        for (tile in terrain.indices) if (numbers[tile] == number && tile != bandit) {
            for (corner in Island.tileCorners[tile]) {
                val owner = ownerOf(corner)
                if (owner != NOBODY) due[owner] = due[owner].more(only(terrain[tile], if (corner in towns) 2 else 1))
            }
        }
        for (resource in 0..4) {
            if (due.sumOf { it[resource] } > supply(resource)) continue
            for (player in due.indices) {
                val cards = only(resource, due[player][resource])
                gained[player] = gained[player].more(cards)
                hands[player] = hands[player].more(cards)
            }
        }
    }

    fun putBack(player: Int, cards: Cards): Boolean {
        if (phase != Phase.DISCARD || owed[player] == 0 || cards.sum() != owed[player]) return false
        if (cards.any { it < 0 } || !hands[player].holds(cards)) return false
        hands[player] = hands[player].less(cards)
        owed[player] = 0
        return owed.any { it > 0 } || goOn(Phase.BANDIT)
    }

    fun moveBandit(tile: Int): Boolean {
        if (phase != Phase.BANDIT || tile == bandit || tile !in terrain.indices) return false
        bandit = tile
        goOn(Phase.STEAL)
        val found = victims()
        return when (found.size) {
            0 -> goOn(Phase.BUILD)
            1 -> steal(found[0])
            else -> true
        }
    }

    /** Whoever has a building at the bandit, with or without cards. */
    fun victims() = if (phase != Phase.STEAL) emptyList() else (0 until players).filter { player ->
        player != turn && Island.tileCorners[bandit].any { ownerOf(it) == player }
    }

    fun steal(victim: Int): Boolean {
        if (victim !in victims()) return false
        val taken = hands[victim].flatMapIndexed { resource, count -> List(count) { resource } }.randomOrNull(random)
        if (taken != null) exchange(turn, NO_CARDS, victim, only(taken, 1))
        return goOn(Phase.BUILD)
    }

    private fun exchange(one: Int, given: Cards, two: Int, gotten: Cards) {
        hands[one] = hands[one].less(given).more(gotten)
        hands[two] = hands[two].less(gotten).more(given)
        changes[one] = Change(two, given, gotten)
        changes[two] = Change(one, gotten, given)
    }

    /** How many equal cards the supply takes for one card. */
    fun rate(player: Int, resource: Int): Int {
        val own = ports.filterKeys { edge -> Island.edges[edge].toList().any { ownerOf(it) == player } }.values
        return if (resource in own) 2 else if (ANY in own) 3 else 4
    }

    fun canGive(resource: Int) = phase == Phase.BUILD && hands[turn][resource] >= rate(turn, resource)
    fun canTrade(give: Int, get: Int) = give != get && canGive(give) && supply(get) > 0

    fun trade(give: Int, get: Int): Boolean {
        if (!canTrade(give, get)) return false
        hands[turn] = hands[turn].less(only(give, rate(turn, give))).more(only(get, 1))
        return goOn()
    }

    private fun isDeal(give: Cards, get: Cards) = (give + get).all { it in 0..SUPPLY } && give.sum() > 0 && get.sum() > 0 &&
        give.zip(get).none { (one, two) -> one > 0 && two > 0 }

    fun offer(give: Cards, get: Cards): Boolean {
        if (phase != Phase.BUILD || !isDeal(give, get) || !hands[turn].holds(give)) return false
        goOn()
        offer = Offer(++lastId, give, get)
        return true
    }

    fun withdraw() = offer != null && goOn()

    fun accept(player: Int): Boolean {
        val open = offer ?: return false
        return hands[player].holds(open.get) && answer(player, open.get, open.give, false)
    }

    fun refuse(player: Int) = answer(player, null, null, false)

    /** Says nothing about whether the other side holds these cards, because that would show a hand. */
    fun counter(player: Int, give: Cards, get: Cards) = isDeal(give, get) && hands[player].holds(give) && answer(player, give, get, true)

    private fun answer(player: Int, give: Cards?, get: Cards?, isCounter: Boolean): Boolean {
        val open = offer ?: return false
        if (player == turn) return false
        val others = open.answers.filter { it.player != player }
        offer = open.copy(answers = (others + Answer(++lastId, player, give, get, isCounter)).sortedBy { it.player })
        return true
    }

    fun choose(answerId: Int): Boolean {
        val chosen = offer?.answers?.find { it.id == answerId } ?: return false
        if (chosen.give == null || chosen.get == null || !hands[turn].holds(chosen.get)) return false
        exchange(turn, chosen.get, chosen.player, chosen.give)
        return goOn()
    }

    fun endTurn(): Boolean {
        if (phase != Phase.BUILD) return false
        turn = (turn + 1) % players
        dice = emptyList()
        gained.fill(NO_CARDS)
        changes.fill(null)
        return goOn(winOr(Phase.ROLL))
    }

    private fun winOr(next: Phase) = if (points(turn) >= GOAL) Phase.OVER else next

    fun route(player: Int) = paths.keys.filter { paths[it] == player }
        .flatMap { Island.edges[it].toList() }.maxOfOrNull { walk(player, it, emptySet()) } ?: 0

    private fun walk(player: Int, corner: Int, walked: Set<Int>): Int {
        if (walked.isNotEmpty() && ownerOf(corner) !in listOf(player, NOBODY)) return 0
        return Island.cornerEdges[corner].filter { paths[it] == player && it !in walked }
            .maxOfOrNull { 1 + walk(player, Island.across(it, corner), walked + it) } ?: 0
    }

    /** `held` is the length of the holder's route before this step. Only a holder with an unbroken route keeps the tile in a tie. */
    private fun awardRoute(held: Int) {
        val lengths = (0 until players).map(::route)
        val longest = lengths.max()
        if (routeHolder != NOBODY && lengths[routeHolder] == longest && longest >= held) return
        routeHolder = if (longest >= ROUTE_LENGTH && lengths.count { it == longest } == 1) lengths.indexOf(longest) else NOBODY
    }

    companion object {
        private val NUMBERS = listOf(2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12)
        private val STRONG = listOf(6, 8)
        /** The printed places of the ports on the coast's 30 edges. */
        private val PORT_STEPS = listOf(1, 4, 7, 11, 14, 17, 21, 24, 27)
    }
}
