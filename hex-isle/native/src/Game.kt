package isle

import kotlin.random.Random

const val WASTELAND = -1
const val ANY = -1
const val NOBODY = -1
const val SUPPLY = 19
const val HAND_LIMIT = 7
const val ROUTE_LENGTH = 5
const val GOAL = 10
const val GUARDS_NEEDED = 3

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

enum class Action(val count: Int, val title: String, val text: String) {
    GUARD(14, "Guard", "Move the bandit, take a card"),
    FREE_PATHS(2, "Free Paths", "Place 2 paths at no cost"),
    BOUNTY(2, "Bounty", "Take 2 cards from the supply"),
    SEIZURE(2, "Seizure", "Take all cards of one kind"),
    HIDDEN_POINT(5, "Hidden Point", "Counts for you, shown at the end")
}

val ACTION_COST: Cards = listOf(0, 0, 1, 1, 1)

/** OUTPOST and PATH are the start round. FREE_PATHS, BOUNTY and SEIZURE carry out the action card of that name. */
enum class Phase { OUTPOST, PATH, ROLL, DISCARD, BANDIT, STEAL, BUILD, FREE_PATHS, BOUNTY, SEIZURE, OVER }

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
    /** What each player got in this turn from the roll, a Bounty or a Seizure. */
    val gained = MutableList(players) { NO_CARDS }
    /** How many cards each player still has to put back after a 7. */
    val owed = MutableList(players) { 0 }
    val changes = MutableList<Change?>(players) { null }
    var routeHolder = NOBODY
    var offer: Offer? = null
    var step = ++lastId
    var seven = 0
    /** The action cards nobody has bought yet, the top one first. */
    var stack = Action.entries.flatMap { action -> List(action.count) { action } }.shuffled(random)
    /** The action cards each player holds, in the order of buying. The last `fresh` ones of the player in turn are from this turn. */
    val actions = MutableList(players) { emptyList<Action>() }
    var fresh = 0
    /** The one action card of this turn, and whether it is still being carried out. */
    var played: Action? = null
    var isActing = false
    var freePaths = 0
    /** The resource that a Seizure of this turn took. */
    var seized = NOBODY
    val guards = MutableList(players) { 0 }
    var guardHolder = NOBODY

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
    private fun openPoints(player: Int) = outposts.values.count { it == player } + 2 * towns.values.count { it == player } +
        (if (routeHolder == player) 2 else 0) + (if (guardHolder == player) 2 else 0)
    fun hiddenPoints(player: Int) = actions[player].count { it == Action.HIDDEN_POINT }
    /** With the Hidden Points, which only the player may know before the end. */
    fun total(player: Int) = openPoints(player) + hiddenPoints(player)
    fun points(player: Int) = if (phase == Phase.OVER) total(player) else openPoints(player)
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
        phase == Phase.FREE_PATHS -> if (kind == Kind.PATH) pathRoom() else emptyList()
        phase != Phase.BUILD || left(turn, kind) == 0 -> emptyList()
        kind == Kind.PATH -> pathRoom()
        kind == Kind.OUTPOST -> Island.corners.indices.filter { hasRoom(it) && hasPath(it) }
        else -> outposts.keys.filter { outposts[it] == turn }
    }

    /** Where the player whose turn it is can build this now. */
    fun places(kind: Kind) = if (phase == Phase.BUILD && !canPay(turn, kind)) emptyList() else room(kind)

    private fun pathRoom() = if (left(turn, Kind.PATH) == 0) emptyList()
        else Island.edges.indices.filter { it !in paths && Island.edges[it].toList().any(::leadsOn) }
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
        val isStart = phase == Phase.OUTPOST || phase == Phase.PATH
        val held = if (routeHolder == NOBODY) 0 else route(routeHolder)
        if (phase == Phase.BUILD) hands[turn] = hands[turn].less(kind.cost)
        if (kind == Kind.TOWN) outposts.remove(place)
        laid(kind)[place] = turn
        if (isStart) return goOnWithStart(kind, place)
        awardRoute(held)
        if (phase == Phase.BUILD) return goOn(winOr(Phase.BUILD))
        freePaths--
        return goOn(winOr(if (freePaths > 0 && pathRoom().isNotEmpty()) Phase.FREE_PATHS else rest()))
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
            0 -> goOn(rest())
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
        return goOn(rest())
    }

    /** Where the turn goes on after the bandit or an action card, which can come before the roll. */
    private fun rest(): Phase {
        isActing = false
        return if (dice.isEmpty()) Phase.ROLL else Phase.BUILD
    }

    fun canBuy() = phase == Phase.BUILD && stack.isNotEmpty() && hands[turn].holds(ACTION_COST)

    fun buy(): Boolean {
        if (!canBuy()) return false
        hands[turn] = hands[turn].less(ACTION_COST)
        actions[turn] += stack.first()
        stack = stack.drop(1)
        fresh++
        return goOn(winOr(Phase.BUILD))
    }

    /** A card that could do nothing at all stays in the hand. Whether a Seizure finds anything is a secret until it is played. */
    fun canPlay(action: Action) = (phase == Phase.ROLL || phase == Phase.BUILD) && played == null &&
        action in actions[turn].dropLast(fresh) && when (action) {
            Action.GUARD, Action.SEIZURE -> true
            Action.FREE_PATHS -> pathRoom().isNotEmpty()
            Action.BOUNTY -> bounty() > 0
            Action.HIDDEN_POINT -> false
        }

    fun play(action: Action): Boolean {
        if (!canPlay(action)) return false
        // Removes the oldest of its kind, so the fresh ones stay the last ones.
        actions[turn] -= action
        played = action
        isActing = true
        val next = when (action) {
            Action.GUARD -> Phase.BANDIT
            Action.FREE_PATHS -> Phase.FREE_PATHS
            Action.BOUNTY -> Phase.BOUNTY
            else -> Phase.SEIZURE
        }
        if (action == Action.GUARD) awardGuard()
        if (action == Action.FREE_PATHS) freePaths = 2
        return goOn(winOr(next))
    }

    private fun awardGuard() {
        guards[turn]++
        if (guards[turn] >= GUARDS_NEEDED && (guardHolder == NOBODY || guards[turn] > guards[guardHolder])) guardHolder = turn
    }

    /** How many cards a Bounty takes now. */
    fun bounty() = minOf(2, (0..4).sumOf(::supply))

    fun take(cards: Cards): Boolean {
        if (phase != Phase.BOUNTY || cards.sum() != bounty() || (0..4).any { cards[it] !in 0..supply(it) }) return false
        hands[turn] = hands[turn].more(cards)
        gained[turn] = gained[turn].more(cards)
        return goOn(rest())
    }

    fun seize(resource: Int): Boolean {
        if (phase != Phase.SEIZURE || resource !in 0..4) return false
        for (player in hands.indices) if (player != turn && hands[player][resource] > 0) {
            val cards = only(resource, hands[player][resource])
            hands[player] = hands[player].less(cards)
            hands[turn] = hands[turn].more(cards)
            gained[turn] = gained[turn].more(cards)
            changes[player] = Change(turn, cards, NO_CARDS)
        }
        seized = resource
        return goOn(rest())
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
        fresh = 0
        played = null
        seized = NOBODY
        return goOn(winOr(Phase.ROLL))
    }

    private fun winOr(next: Phase) = if (total(turn) >= GOAL) Phase.OVER else next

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
