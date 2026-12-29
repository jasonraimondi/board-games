package pokemon

import org.junit.Assert.*

class Script(private vararg val flips: Boolean, tops: List<String> = emptyList(), private val dealt: List<CardDef> = DEALT) : Chance {
    private val hands = tops.toMutableList()
    private var flipped = 0

    override fun flip() = flips[flipped++]

    override fun shuffle(cards: List<Int>): List<Int> {
        val left = cards.toMutableList()
        val top = hands.removeAt(0).split(" ").filter { it.isNotEmpty() }.map { number -> left.first { dealt[it].number == number }.also { left.remove(it) } }
        return top + left
    }

    fun assertUsedUp() {
        assertTrue(hands.isEmpty())
        assertEquals(flips.size, flipped)
    }
}

class Half(private val player: Int, private val dealt: List<CardDef> = DEALT) {
    private val left = dealt.indices.filter { it / 60 == player }.toMutableList()

    fun take(numbers: String) = numbers.split(" ").filter { it.isNotEmpty() }.map { number ->
        left.first { dealt[it].number == number }.also { left.remove(it) }
    }

    fun pokemon(id: Int, stack: String, energy: String = "", damage: Int = 0) =
        InPlay(id, take(stack), take(energy), damage = damage)

    fun side(active: InPlay, vararg bench: InPlay, hand: String = "", prizes: Int = 6, deck: Int = 20, discard: String? = null): Side {
        val held = take(hand)
        if (discard != null) {
            val gone = take(discard)
            return Side(left.drop(prizes), held, List(6) { left.take(prizes).getOrNull(it) }, gone, active, bench.toList())
        }
        val drawn = left.take(deck)
        val aside = left.drop(deck).take(prizes)
        return Side(drawn, held, List(6) { aside.getOrNull(it) }, left.drop(deck + prizes), active, bench.toList())
    }
}

/** Sixty cards that no offered deck holds together: [cards], filled up with [filler]. */
fun mixed(cards: String, filler: String) = cards.split(" ").let { it + List(60 - it.size) { filler } }.map(BOOK.cards::getValue)

class Table(turn: Int, player: Int, chance: Chance = Script(), decks: List<String> = FIRST_DECKS,
            private val halves: List<List<CardDef>> = decks.map(BOOK::deck), sides: (Half, Half) -> List<Side>) {
    private val dealt = halves.flatten()
    val game = Game(halves, chance, State(
        sides(Half(0, dealt), Half(1, dealt)), turn, player, Phase.Turn, listOf(Step.OpenMenu), nextPokemon = 100
    ))
    val state get() = game.state

    fun side(player: Int) = state.sides[player]
    fun active(player: Int) = side(player).active!!
    fun kinds() = state.asks.map { it.player to it.kind }
    fun keys(player: Int) = state.asks.single { it.player == player }.options.map { it.key }
    fun choose(player: Int, vararg picks: String) =
        assertTrue(game.answer(state.asks.single { it.player == player }.id, player, picks.toList()))
    fun numbers(cards: List<Int>) = cards.map { dealt[it].number }
    fun inHand(player: Int, number: String) = side(player).hand.first { dealt[it].number == number }
    fun plays(player: Int, number: String) = keys(player).filter { it.startsWith("play:${inHand(player, number)}") }
        .map { it.removePrefix("play:${inHand(player, number)}").removePrefix(":") }
    fun play(player: Int, number: String, target: Int? = null) =
        choose(player, "play:${inHand(player, number)}" + if (target == null) "" else ":$target")
}

fun numbers(cards: List<Int>) = cards.map { DEALT[it].number }

fun assertWholeDecks(state: State) {
    for ((player, side) in state.sides.withIndex()) {
        val inPlay = side.inPlay().flatMap { it.stack + it.energy + it.plusPower + it.defenders }
        val all = side.deck + side.hand + side.prizes.filterNotNull() + side.discard + inPlay
        assertEquals(List(60) { it + 60 * player }, all.sorted())
    }
}

/** Every Damage Swap counts as one choice. With each as its own, a player at random would move damage to and fro without end. */
fun evenly(keys: List<String>, random: java.util.Random) = keys.partition { it.startsWith("swap") }
    .let { (swaps, others) -> if (swaps.isEmpty()) others else others + swaps[random.nextInt(swaps.size)] }

/** Every ordered pair of decks in turn, also the same deck on both sides. */
fun pairing(seed: Long) = (seed % PAIRINGS).toInt().let { listOf(DECKS[it / DECKS.size], DECKS[it % DECKS.size]) }
val PAIRINGS = DECKS.size * DECKS.size
