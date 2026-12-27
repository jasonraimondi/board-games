package family

private const val BASE = 15
private val RANKS = listOf("Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten",
    "Jack", "Queen", "King", "Ace")

class BestHand(val score: Int, val cards: List<String>) {
    val name: String get() {
        val (category, first, second) = generateSequence(score) { it / BASE }.take(6).map { it % BASE }.toList().reversed()
        fun one(rank: Int) = RANKS[rank - 2]
        fun many(rank: Int) = if (rank == 6) "Sixes" else one(rank) + "s"
        return when (category) {
            8 -> if (first == 14) "Royal flush" else "Straight flush"
            7 -> "Four ${many(first)}"
            6 -> "Full house, ${many(first)} and ${many(second)}"
            5 -> "Flush"
            4 -> "Straight"
            3 -> "Three ${many(first)}"
            2 -> "Two pair, ${many(first)} and ${many(second)}"
            1 -> "Pair of ${many(first)}"
            else -> "${one(first)} high"
        }
    }
}

fun bestHand(cards: List<String>): BestHand = when (cards.size) {
    5 -> BestHand(rank(cards), cards)
    else -> {
        require(cards.size in 6..7)
        cards.map { bestHand(cards - it) }.maxBy { it.score }
    }
}

fun bestFive(cards: List<String>) = bestHand(cards).score

private fun rank(cards: List<String>): Int {
    val counts = cards.groupingBy { "23456789TJQKA".indexOf(it[0]) + 2 }.eachCount()
    val ranks = counts.keys.sortedWith(compareByDescending<Int> { counts[it] }.thenByDescending { it })
    val flush = cards.all { it[1] == cards.first()[1] }
    val straight = when {
        ranks == listOf(14, 5, 4, 3, 2) -> 5
        ranks.size == 5 && ranks.first() - ranks.last() == 4 -> ranks.first()
        else -> 0
    }
    val groups = ranks.map { counts.getValue(it) }
    val category = when {
        flush && straight > 0 -> 8
        groups[0] == 4 -> 7
        groups[0] == 3 && groups[1] == 2 -> 6
        flush -> 5
        straight > 0 -> 4
        groups[0] == 3 -> 3
        groups[0] == 2 && groups[1] == 2 -> 2
        groups[0] == 2 -> 1
        else -> 0
    }
    val kickers = if (straight > 0) listOf(straight) else ranks
    var score = category
    repeat(5) { score = score * BASE + kickers.getOrElse(it) { 0 } }
    return score
}
