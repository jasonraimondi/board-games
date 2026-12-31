package isle

import kotlin.random.Random

/** The next step of a simple player, as the player and the command. A wild one takes any legal step. */
class Bot(private val random: Random, private val isWild: Boolean = false, private val trades: Boolean = true) {
    fun step(game: Game): Pair<Int, String> {
        val turn = game.turn
        val step = game.step
        if (game.offer != null) return aboutOffer(game)
        return when (game.phase) {
            Phase.OUTPOST -> turn to "outpost:$step:${game.places(Kind.OUTPOST).let { if (isWild) it.random(random) else best(game, it) }}"
            Phase.PATH -> turn to "path:$step:${game.places(Kind.PATH).random(random)}"
            Phase.ROLL -> turn to (cardToPlay(game) ?: "roll:$step")
            Phase.DISCARD -> game.waiting().random(random).let { it to "back:${game.seven}:${text(firstCards(game.hands[it], game.owed[it]))}" }
            Phase.BANDIT -> turn to "tile:$step:${(0..18).filter { it != game.bandit }.random(random)}"
            Phase.STEAL -> turn to "steal:$step:${game.victims().random(random)}"
            Phase.FREE_PATHS -> turn to "path:$step:${game.places(Kind.PATH).random(random)}"
            Phase.BOUNTY -> turn to "take:$step:${text(anyCards(game))}"
            Phase.SEIZURE -> turn to "seize:$step:${random.nextInt(5)}"
            Phase.BUILD -> turn to if (trades && random.nextInt(6) == 0 && game.hands[turn].sum() > 0) offer(game) else if (isWild) wildBuild(game) else build(game)
            Phase.OVER -> error("The game is over")
        }
    }

    private fun cardToPlay(game: Game) = Action.entries.filter(game::canPlay).takeIf { it.isNotEmpty() && random.nextInt(3) == 0 }
        ?.let { "action:${game.step}:${it.random(random).ordinal}" }

    private fun anyCards(game: Game): Cards {
        val supply = (0..4).flatMap { resource -> List(game.supply(resource)) { resource } }.shuffled(random).take(2)
        return List(5) { resource -> supply.count { it == resource } }
    }

    private fun offer(game: Game): String {
        val hand = game.hands[game.turn]
        val give = (0..4).filter { hand[it] > 0 }.random(random)
        return "offer:${game.step}:${text(only(give, random.nextInt(1, hand[give] + 1)))}:${text(only((give + random.nextInt(1, 5)) % 5, random.nextInt(1, 3)))}"
    }

    private fun aboutOffer(game: Game): Pair<Int, String> {
        val open = game.offer!!
        val asked = game.waiting().filter { it != game.turn }
        if (asked.isEmpty() || random.nextInt(10) == 0) {
            val good = open.answers.filter { it.get != null && game.hands[game.turn].holds(it.get) }
            return game.turn to if (good.isEmpty()) "withdraw:${game.step}" else "choose:${good.random(random).id}"
        }
        val player = asked.random(random)
        val hand = game.hands[player]
        val own = (0..4).filter { hand[it] > 0 }
        return player to when {
            random.nextBoolean() && hand.holds(open.get) -> "yes:${open.id}"
            random.nextBoolean() && own.isNotEmpty() -> own.random(random).let {
                "counter:${open.id}:${text(only(it, 1))}:${text(only((it + random.nextInt(1, 5)) % 5, 1))}"
            }
            else -> "no:${open.id}"
        }
    }

    private fun wildBuild(game: Game): String {
        val found = mutableListOf("end:${game.step}")
        for (kind in Kind.entries) game.places(kind).mapTo(found) { "${kind.name.lowercase()}:${game.step}:$it" }
        if (game.canBuy()) found += "buy:${game.step}"
        Action.entries.filter(game::canPlay).mapTo(found) { "action:${game.step}:${it.ordinal}" }
        for (give in 0..4) for (get in 0..4) if (game.canTrade(give, get)) found += "trade:${game.step}:$give:$get"
        return found.random(random)
    }

    private fun build(game: Game): String {
        val step = game.step
        for (kind in listOf(Kind.TOWN, Kind.OUTPOST)) game.places(kind).takeIf { it.isNotEmpty() }?.let {
            return "${kind.name.lowercase()}:$step:${best(game, it)}"
        }
        cardToPlay(game)?.let { return it }
        if (game.canBuy() && random.nextInt(3) == 0) return "buy:$step"
        val goals = mutableListOf(Kind.TOWN)
        if (game.left(game.turn, Kind.OUTPOST) > 0) goals += if (game.room(Kind.OUTPOST).isNotEmpty()) Kind.OUTPOST else Kind.PATH
        if (Kind.PATH in goals && game.places(Kind.PATH).isNotEmpty()) return "path:$step:${game.places(Kind.PATH).random(random)}"
        val hand = game.hands[game.turn]
        for (kind in goals) for (get in 0..4) if (hand[get] < kind.cost[get]) for (give in 0..4) {
            if (game.canTrade(give, get) && hand[give] - game.rate(game.turn, give) >= kind.cost[give]) return "trade:$step:$give:$get"
        }
        return "end:$step"
    }

    private fun best(game: Game, spots: List<Int>): Int {
        fun worth(corner: Int) = Island.cornerTiles[corner].sumOf { Island.chances(game.numbers[it]) }
        val most = spots.maxOf(::worth)
        return spots.filter { worth(it) == most }.random(random)
    }

    companion object {
        fun text(cards: Cards) = cards.joinToString(",")

        fun firstCards(hand: Cards, count: Int): Cards {
            var rest = count
            return hand.map { minOf(rest, it).also { taken -> rest -= taken } }
        }
    }
}
