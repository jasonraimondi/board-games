package pokemon

interface Chance {
    fun flip(): Boolean
    fun shuffle(cards: List<Int>): List<Int>
}

class Dice(seed: Long) : Chance {
    private val random = java.util.Random(seed)
    override fun flip() = random.nextBoolean()
    override fun shuffle(cards: List<Int>) = cards.shuffled(random)
}

class Game(decks: List<List<CardDef>>, chance: Chance) : Engine {
    override val cards = decks.flatten()
    override var state = State(sides = List(2) { player ->
        val deck = chance.shuffle(List(decks[player].size) { it + player * decks[0].size })
        Side(deck = deck.drop(7), hand = deck.take(7))
    })
        private set

    override fun answer(ask: Int, player: Int, picks: List<String>) = false
}
