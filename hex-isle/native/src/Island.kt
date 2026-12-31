package isle

import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** The shape of every island: tiles, corners and edges, each known by its number. */
object Island {
    /** The middle of each tile and the place of each corner, in half tile widths and quarter tile heights. */
    val tiles = mutableListOf<Pair<Int, Int>>()
    val corners = mutableListOf<Pair<Int, Int>>()
    /** The six corners of each tile, clockwise from the top. */
    val tileCorners = mutableListOf<List<Int>>()
    /** The two corners of each edge. */
    val edges = mutableListOf<Pair<Int, Int>>()
    val cornerEdges = mutableListOf<MutableList<Int>>()
    val cornerTiles = mutableListOf<MutableList<Int>>()
    /** The edges on the sea, clockwise. */
    val coast: List<Int>

    init {
        val around = listOf(0 to -2, 1 to -1, 1 to 1, 0 to 2, -1 to 1, -1 to -1)
        val uses = mutableListOf<Int>()
        for ((row, width) in listOf(3, 4, 5, 4, 3).withIndex()) for (column in 0 until width) {
            val middle = (column * 2 - width + 1) to (row - 2) * 3
            tiles += middle
            val own = around.map { (x, y) ->
                val spot = middle.first + x to middle.second + y
                if (spot !in corners) {
                    corners += spot
                    cornerEdges += mutableListOf<Int>()
                    cornerTiles += mutableListOf<Int>()
                }
                corners.indexOf(spot).also { cornerTiles[it] += tiles.lastIndex }
            }
            tileCorners += own
            for (side in 0..5) {
                val one = own[side]
                val two = own[(side + 1) % 6]
                val ends = min(one, two) to max(one, two)
                if (ends !in edges) {
                    edges += ends
                    uses += 0
                    cornerEdges[one] += edges.lastIndex
                    cornerEdges[two] += edges.lastIndex
                }
                uses[edges.indexOf(ends)]++
            }
        }
        coast = edges.indices.filter { uses[it] == 1 }.sortedBy { edge ->
            val (one, two) = edges[edge].toList().map { corners[it] }
            atan2((one.second + two.second).toDouble(), (one.first + two.first) * sqrt(3.0))
        }
    }

    fun across(edge: Int, corner: Int) = edges[edge].let { if (it.second == corner) it.first else it.second }
    fun neighbors(corner: Int) = cornerEdges[corner].map { across(it, corner) }
    fun tilesAt(edge: Int) = edges[edge].let { cornerTiles[it.first].intersect(cornerTiles[it.second].toSet()) }
    fun chances(number: Int) = if (number == 0) 0 else 6 - abs(7 - number)
}
