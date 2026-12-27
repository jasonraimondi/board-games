package family

fun bestFive(cards: List<String>): Int {
    require(cards.size == 7)
    var best = 0
    for (i in 0..5) for (j in i + 1..6) {
        best = maxOf(best, rank(cards.filterIndexed { k, _ -> k != i && k != j }))
    }
    return best
}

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
    repeat(5) { score = score * 15 + kickers.getOrElse(it) { 0 } }
    return score
}
