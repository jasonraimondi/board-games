package isle

import kotlin.random.Random
import org.junit.Assert.*
import org.junit.Test

private const val N = WASTELAND
/** Tile 0 is the first of the upper row, tile 18 the last of the lower row. */
private val TERRAIN = listOf(0, 1, 2, 3, 4, 0, 1, 2, 3, N, 4, 0, 1, 2, 3, 4, 0, 2, 3)
private val NUMBERS = listOf(5, 6, 9, 10, 8, 3, 4, 11, 12, 0, 2, 3, 4, 5, 8, 9, 10, 6, 11)
private val RICH = listOf(5, 5, 5, 5, 5)
private fun cards(vararg counts: Int) = counts.toList()

class RulesTest {
    /** Three players in the middle of a game, the first of them to build, with empty hands. */
    private fun deal(phase: Phase = Phase.BUILD) = Game(3, random = Random(5)).apply {
        terrain = TERRAIN
        numbers = NUMBERS
        bandit = 9
        ports = emptyMap()
        first = 0
        turn = 0
        this.phase = phase
    }

    private fun edge(one: Int, two: Int) = Island.edges.indexOf(minOf(one, two) to maxOf(one, two))

    private fun Game.lay(player: Int, vararg corners: Int) {
        corners.toList().zipWithNext { one, two -> paths[edge(one, two)] = player }
    }

    @Test fun theIsland() {
        assertEquals(listOf(19, 54, 72, 30), listOf(Island.tiles.size, Island.corners.size, Island.edges.size, Island.coast.size))
        assertEquals("next to corner 2", listOf(1, 3, 9), Island.neighbors(2).sorted())
        assertEquals("tiles at corner 2", listOf(0, 1, 4), Island.cornerTiles[2].sorted())
        for (index in 0..29) {
            val here = Island.edges[Island.coast[index]].toList()
            assertEquals("each coast edge touches the next", 1, here.intersect(Island.edges[Island.coast[(index + 1) % 30]].toList().toSet()).size)
        }
        val seen = mutableSetOf<List<Int>>()
        repeat(200) {
            val game = Game(4, random = Random(it))
            seen += game.terrain
            assertEquals(listOf(-1, 0, 0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4), game.terrain.sorted())
            assertEquals(listOf(0, 2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12), game.numbers.sorted())
            assertEquals("the bandit starts on the wasteland, which has no number", listOf(N, 0), listOf(game.terrain[game.bandit], game.numbers[game.bandit]))
            val strong = (0..18).filter { tile -> game.numbers[tile] in listOf(6, 8) }.map { tile -> Island.tiles[tile] }
            for (one in strong) for (two in strong) {
                assertFalse("a 6 or 8 next to another", (one.first - two.first to one.second - two.second) in listOf(2 to 0, 1 to 3, -1 to 3))
            }
            assertEquals(listOf(-1, -1, -1, -1, 0, 1, 2, 3, 4), game.ports.values.sorted())
            assertEquals("no two ports share a corner", 18, game.ports.keys.flatMap { edge -> Island.edges[edge].toList() }.toSet().size)
        }
        assertTrue("islands differ", seen.size > 190)
    }

    @Test fun thePlacesOfThePorts() {
        val (upperRight, right, lowerRight, lowerLeft, left) = listOf(0, 1, 2, 3, 4)
        val upperLeft = 5
        val printed = listOf(0 to upperLeft, 1 to upperRight, 6 to upperRight, 11 to right, 15 to lowerRight, 17 to lowerRight,
            16 to lowerLeft, 12 to left, 3 to left)
        val edges = printed.map { (tile, side) -> edge(Island.tileCorners[tile][side], Island.tileCorners[tile][(side + 1) % 6]) }
        assertEquals(edges.toSet(), Game(4).ports.keys)
    }

    @Test fun startRound() {
        val game = Game(4)
        game.terrain = TERRAIN
        game.first = 2
        game.turn = 2
        val order = mutableListOf<Int>()
        // Far apart, so that each is legal; the last four are second outposts.
        for (corner in listOf(0, 7, 12, 16, 20, 27, 40, 2)) {
            order += game.turn
            assertFalse("no roll in the start round", game.roll(3, 4))
            assertTrue("a start outpost at $corner", game.build(Kind.OUTPOST, corner))
            assertEquals("the start path touches the new outpost", Island.cornerEdges[corner], game.places(Kind.PATH))
            assertTrue(game.build(Kind.PATH, game.places(Kind.PATH)[0]))
        }
        assertEquals(listOf(2, 3, 0, 1, 1, 0, 3, 2), order)
        assertEquals("then the first player rolls", Phase.ROLL to 2, game.phase to game.turn)
        assertEquals("cards for the second outpost only, from tiles 0, 1 and 4", cards(1, 1, 0, 0, 1), game.hands[2])
    }

    @Test fun harvest() {
        var game = deal(Phase.ROLL)
        game.outposts[2] = 0
        game.towns[19] = 1
        assertTrue(game.roll(3, 5))
        assertEquals("an 8 gives an outpost 1 ore and a town 2, also off turn",
            listOf(cards(0, 0, 0, 0, 1), cards(0, 0, 0, 0, 2), cards(0, 0, 0, 0, 0)), game.hands)
        assertEquals(Phase.BUILD, game.phase)
        assertFalse("one roll in a turn", game.roll(3, 5))
        game = deal(Phase.ROLL)
        game.outposts[2] = 0
        game.roll(2, 3)
        assertEquals("a 5 gives wood from tile 0", cards(1, 0, 0, 0, 0), game.hands[0])
        game = deal(Phase.ROLL)
        game.outposts[2] = 0
        game.bandit = 4
        game.roll(4, 4)
        assertEquals("a tile with the bandit gives nothing", NO_CARDS, game.hands[0])
    }

    @Test fun shortSupply() {
        var game = deal(Phase.ROLL)
        game.outposts[2] = 0
        game.towns[19] = 1
        game.hands[2] = cards(0, 0, 0, 0, 17)
        game.roll(4, 4)
        assertEquals("two players are owed 3 ore and 2 are left: nobody gets any", listOf(0, 0), listOf(game.hands[0][4], game.hands[1][4]))
        game = deal(Phase.ROLL)
        game.towns[19] = 1
        game.outposts[Island.tileCorners[14][0]] = 0
        game.hands[2] = cards(0, 0, 0, 0, 18)
        game.roll(4, 4)
        assertEquals("one player alone is owed 2 ore and 1 is left: none either", 0, game.hands[1][4])
        assertEquals("the grain of the same roll is not affected", cards(0, 0, 0, 1, 0), game.hands[0])
    }

    @Test fun costs() {
        val game = deal()
        game.outposts[2] = 0
        game.lay(0, 2, 9, 8)
        game.hands[0] = RICH
        assertTrue(game.build(Kind.PATH, edge(2, 1)))
        assertEquals("a path costs 1 wood and 1 brick", cards(4, 4, 5, 5, 5), game.hands[0])
        assertTrue(game.build(Kind.OUTPOST, 8))
        assertEquals("an outpost costs 1 wood, 1 brick, 1 wool and 1 grain", cards(3, 3, 4, 4, 5), game.hands[0])
        assertTrue(game.build(Kind.TOWN, 2))
        assertEquals("a town costs 2 grain and 3 ore", cards(3, 3, 4, 2, 2), game.hands[0])
        assertEquals("a town takes the place of the outpost", mapOf(8 to 0) to mapOf(2 to 0), game.outposts to game.towns)
        assertFalse("no town with only 2 ore", game.build(Kind.TOWN, 8))
        game.hands[0] = cards(1, 0, 5, 5, 5)
        assertEquals("no path without brick", emptyList<Int>(), game.places(Kind.PATH))
        game.hands[0] = cards(1, 1, 1, 0, 0)
        assertEquals("no outpost without grain", emptyList<Int>(), game.places(Kind.OUTPOST))
    }

    @Test fun spacing() {
        var game = deal(Phase.OUTPOST)
        game.outposts[2] = 1
        for (corner in listOf(2, 1, 3, 9)) assertFalse("corner $corner is taken or next to an outpost", game.build(Kind.OUTPOST, corner))
        assertTrue("two edges away is far enough", game.build(Kind.OUTPOST, 14))
        game = deal()
        game.hands[0] = RICH
        game.lay(0, 2, 9, 8)
        game.towns[2] = 1
        assertEquals("an outpost needs an own path and room from a town", listOf(8), game.places(Kind.OUTPOST))
    }

    @Test fun connectedPaths() {
        val game = deal()
        game.hands[0] = RICH
        assertEquals("a path needs something to start from", emptyList<Int>(), game.places(Kind.PATH))
        game.outposts[2] = 0
        assertEquals("from an own outpost", setOf(edge(2, 1), edge(2, 3), edge(2, 9)), game.places(Kind.PATH).toSet())
        game.lay(0, 2, 9)
        assertEquals("and from an own path", setOf(edge(2, 1), edge(2, 3), edge(9, 8), edge(9, 18)), game.places(Kind.PATH).toSet())
        game.outposts[9] = 1
        assertEquals("but not through another player's outpost", setOf(edge(2, 1), edge(2, 3)), game.places(Kind.PATH).toSet())
        assertFalse("one path on each edge", game.build(Kind.PATH, edge(2, 9)))
    }

    @Test fun stock() {
        val game = deal()
        game.hands[0] = RICH
        game.lay(0, 2, 9, 8)
        for (corner in listOf(20, 24, 30, 40, 50)) game.outposts[corner] = 0
        assertEquals("all five outposts are out", 0, game.left(0, Kind.OUTPOST))
        assertEquals("so there is no sixth", emptyList<Int>(), game.places(Kind.OUTPOST))
        game.build(Kind.TOWN, 20)
        assertEquals("a town gives one back", listOf(2, 8, 9), game.places(Kind.OUTPOST))
    }

    @Test fun seven() {
        var game = deal(Phase.ROLL)
        game.outposts[2] = 0
        game.hands[0] = cards(7, 0, 0, 0, 0)
        game.hands[1] = cards(3, 3, 3, 0, 0)
        game.hands[2] = cards(0, 0, 0, 0, 8)
        game.roll(6, 1)
        assertEquals("7 cards are safe, and 9 and 8 cards put back 4", listOf(0, 4, 4), game.owed)
        assertEquals(Phase.DISCARD to listOf(1, 2), game.phase to game.waiting())
        assertFalse("the bandit waits", game.moveBandit(0))
        assertFalse("3 are too few", game.putBack(1, cards(3, 0, 0, 0, 0)))
        assertFalse("cards that are not there", game.putBack(1, cards(4, 0, 0, 0, 0)))
        assertFalse("less than none", game.putBack(1, cards(3, 3, -2, 0, 0)))
        assertFalse("a player who owes nothing", game.putBack(0, NO_CARDS))
        assertTrue("the later player may be first", game.putBack(2, cards(0, 0, 0, 0, 4)))
        assertEquals("the table waits for the other one", Phase.DISCARD to listOf(1), game.phase to game.waiting())
        assertTrue("a mix", game.putBack(1, cards(1, 2, 1, 0, 0)))
        assertEquals("then the bandit moves", Phase.BANDIT, game.phase)
        assertEquals(listOf(cards(7, 0, 0, 0, 0), cards(2, 1, 2, 0, 0), cards(0, 0, 0, 0, 4)), game.hands)
        assertFalse("the bandit must leave its tile", game.moveBandit(9))
        game = deal(Phase.ROLL)
        game.roll(3, 4)
        assertEquals("nobody has too many cards", Phase.BANDIT, game.phase)
    }

    @Test fun robbing() {
        var game = deal(Phase.BANDIT)
        game.outposts[2] = 0
        game.moveBandit(0)
        assertEquals("nobody to rob but oneself", Phase.BUILD to 0, game.phase to game.bandit)
        game = deal(Phase.BANDIT)
        game.outposts[2] = 1
        game.moveBandit(0)
        assertEquals("a single victim without cards", Phase.BUILD to NO_CARDS, game.phase to game.hands[0])
        game = deal(Phase.BANDIT)
        game.outposts[2] = 1
        game.hands[1] = cards(0, 0, 2, 0, 0)
        game.moveBandit(0)
        assertEquals("a single victim loses one card at once", listOf(cards(0, 0, 1, 0, 0), cards(0, 0, 1, 0, 0), NO_CARDS), game.hands)
        assertEquals(Phase.BUILD, game.phase)
        game = deal(Phase.BANDIT)
        game.outposts[2] = 1
        game.towns[0] = 2
        game.hands[1] = cards(0, 0, 1, 0, 0)
        game.hands[2] = cards(0, 0, 0, 3, 0)
        game.moveBandit(0)
        assertEquals("a choice of two", Phase.STEAL to listOf(1, 2), game.phase to game.victims())
        assertFalse("not oneself", game.steal(0))
        assertTrue("the second one", game.steal(2))
        assertEquals("one grain changes hands", listOf(cards(0, 0, 0, 1, 0), cards(0, 0, 1, 0, 0), cards(0, 0, 0, 2, 0)), game.hands)
        assertEquals(Phase.BUILD, game.phase)
        game = deal(Phase.BANDIT)
        game.outposts[2] = 1
        game.towns[0] = 2
        game.hands[1] = cards(0, 0, 1, 0, 0)
        game.moveBandit(0)
        assertEquals("a player without cards can be chosen", listOf(1, 2), game.victims())
        assertTrue(game.steal(2))
        assertEquals("and gives nothing", listOf(NO_CARDS, cards(0, 0, 1, 0, 0), NO_CARDS), game.hands)
        assertEquals(Phase.BUILD, game.phase)
    }

    @Test fun tradingWithTheSupply() {
        val game = deal()
        game.hands[0] = cards(4, 0, 3, 2, 0)
        assertFalse("3 wool are not enough without a port", game.canTrade(2, 4))
        assertFalse("wood for wood", game.canTrade(0, 0))
        assertTrue("4 wood for 1 ore", game.trade(0, 4))
        assertEquals(cards(0, 0, 3, 2, 1), game.hands[0])
        game.outposts[0] = 0
        game.ports = mapOf(edge(0, 1) to ANY)
        assertTrue("3 wool for 1 brick at a general port", game.trade(2, 1))
        assertEquals(cards(0, 1, 0, 2, 1), game.hands[0])
        game.ports = mapOf(edge(0, 1) to ANY, edge(0, 5) to 3)
        assertEquals("2 grain, 3 of the rest, and 4 for others", listOf(2, 3, 4), listOf(game.rate(0, 3), game.rate(0, 0), game.rate(1, 3)))
        assertTrue("2 grain for 1 wood", game.trade(3, 0))
        assertEquals(cards(1, 1, 0, 0, 1), game.hands[0])
        game.hands[0] = cards(4, 1, 0, 0, 1)
        game.hands[1] = cards(0, 0, 0, 0, 18)
        assertFalse("no ore is left in the supply", game.canTrade(0, 4))
    }

    @Test fun longestRoute() {
        var game = deal()
        game.hands[0] = RICH
        game.outposts[0] = 0
        game.lay(0, 0, 1, 2, 3, 4)
        assertEquals("4 paths are too short", 4 to NOBODY, game.route(0) to game.routeHolder)
        game.build(Kind.PATH, edge(4, 5))
        assertEquals("5 paths give 2 points", listOf(5, 0, 3), listOf(game.route(0), game.routeHolder, game.points(0)))
        game.lay(0, 2, 9)
        assertEquals("a side branch does not count", 5, game.route(0))
        game.build(Kind.PATH, edge(5, 0))
        assertEquals("a ring with a branch is one line of 7", 7, game.route(0))
        game = deal()
        game.lay(0, 0, 1, 2, 3, 4, 5)
        game.lay(1, 7, 10, 11, 12, 13)
        game.routeHolder = 0
        game.turn = 1
        game.hands[1] = RICH
        game.build(Kind.PATH, edge(7, 8))
        assertEquals("a tie leaves it where it is", 5 to 0, game.route(1) to game.routeHolder)
        assertFalse("a taken edge", game.build(Kind.PATH, edge(12, 11)))
        game.build(Kind.PATH, edge(13, 8))
        assertEquals("a longer route takes it", 6 to 1, game.route(1) to game.routeHolder)
        game = deal()
        game.lay(0, 0, 1, 2, 3, 4, 5)
        game.lay(1, 2, 9)
        game.routeHolder = 0
        game.turn = 1
        game.hands[1] = RICH
        assertTrue("an outpost on another player's route", game.build(Kind.OUTPOST, 2))
        assertEquals("breaks it", 3 to NOBODY, game.route(0) to game.routeHolder)
        for ((other, holder) in listOf(5 to NOBODY, 6 to 1)) {
            game = deal()
            game.lay(0, 9, 2, 3, 4, 5, 0, 1)
            game.lay(1, 1, 2)
            game.lay(1, 8, 7, 10, 11, 12, 13)
            if (other == 6) game.lay(1, 13, 8)
            game.routeHolder = 0
            game.turn = 1
            game.hands[1] = RICH
            assertEquals(6, game.route(0))
            assertTrue(game.build(Kind.OUTPOST, 2))
            assertEquals("a broken route of 5 against $other", listOf(5, other, holder), listOf(game.route(0), game.route(1), game.routeHolder))
        }
    }

    @Test fun victory() {
        var game = deal()
        for (corner in listOf(0, 20, 30, 40)) game.towns[corner] = 0
        game.outposts[50] = 0
        game.lay(0, 2, 9, 8)
        game.hands[0] = RICH
        assertEquals("9 points are not enough", 9 to Phase.BUILD, game.points(0) to game.phase)
        game.build(Kind.OUTPOST, 8)
        assertEquals("10 points win at once", listOf(10, Phase.OVER, 0, emptyList<Int>()), listOf(game.points(0), game.phase, game.turn, game.waiting()))
        assertFalse("nothing follows", game.endTurn())
        game = deal()
        for (corner in listOf(0, 20, 30, 40)) game.towns[corner] = 1
        for (corner in listOf(50, 44)) game.outposts[corner] = 1
        game.hands[0] = cards(1, 1, 0, 0, 0)
        game.outposts[2] = 0
        game.build(Kind.PATH, edge(2, 9))
        assertEquals("10 points do not win in another player's turn", Phase.BUILD, game.phase)
        game.endTurn()
        assertEquals("but when the own turn comes", Phase.OVER to 1, game.phase to game.turn)
    }

    /** The first player offers 1 wood for 1 ore; the second holds 2 ore, the third none. */
    private fun offered() = deal().apply {
        hands[0] = cards(2, 0, 0, 0, 0)
        hands[1] = cards(0, 0, 0, 1, 2)
        hands[2] = cards(0, 0, 3, 0, 0)
        assertTrue(offer(cards(1, 0, 0, 0, 0), cards(0, 0, 0, 0, 1)))
    }

    @Test fun offersThatAreNotAllowed() {
        val game = deal()
        game.hands[0] = cards(2, 0, 1, 0, 0)
        val wood = cards(1, 0, 0, 0, 0)
        assertFalse("no gifts", game.offer(wood, NO_CARDS))
        assertFalse("and none to the player whose turn it is", game.offer(NO_CARDS, wood))
        assertFalse("like for like", game.offer(cards(2, 0, 0, 0, 0), wood))
        assertFalse("the same resource among others", game.offer(cards(1, 0, 1, 0, 0), wood))
        assertFalse("cards that are not there", game.offer(cards(3, 0, 0, 0, 0), cards(0, 0, 0, 0, 1)))
        assertFalse("less than none", game.offer(cards(2, 0, -1, 0, 0), cards(0, 0, 0, 0, 1)))
        for (phase in Phase.entries - Phase.BUILD) {
            game.phase = phase
            assertFalse("no trade in $phase", game.offer(wood, cards(0, 0, 0, 0, 1)))
        }
    }

    @Test fun tradingBetweenPlayers() {
        var game = offered()
        assertEquals("the others answer", listOf(1, 2), game.waiting())
        assertFalse("the offering player does not", game.accept(0))
        assertFalse("nobody can accept without the cards", game.accept(2))
        assertTrue(game.refuse(2))
        assertEquals(listOf(1), game.waiting())
        assertTrue(game.accept(1))
        assertEquals("the offering player chooses", listOf(0), game.waiting())
        assertEquals("nothing has moved yet", cards(2, 0, 0, 0, 0), game.hands[0])
        assertFalse("a no cannot be chosen", game.choose(game.offer!!.answers[1].id))
        assertTrue(game.choose(game.offer!!.answers[0].id))
        assertEquals(listOf(cards(1, 0, 0, 0, 1), cards(1, 0, 0, 1, 1), cards(0, 0, 3, 0, 0)), game.hands)
        assertEquals("one trade ends the offer, and the turn goes on", null to Phase.BUILD, game.offer to game.phase)
        game = offered()
        assertTrue("2 wool for 1 wood instead", game.counter(2, cards(0, 0, 2, 0, 0), cards(1, 0, 0, 0, 0)))
        assertTrue("cards that the other side may lack", game.counter(1, cards(0, 0, 0, 1, 0), cards(0, 3, 0, 0, 0)))
        assertFalse("but not cards that the player lacks", game.counter(1, cards(0, 0, 0, 2, 0), cards(1, 0, 0, 0, 0)))
        val (one, two) = game.offer!!.answers
        assertFalse("the offering player has no brick", game.choose(one.id))
        assertTrue(game.choose(two.id))
        assertEquals(listOf(cards(1, 0, 2, 0, 0), cards(0, 0, 0, 1, 2), cards(1, 0, 1, 0, 0)), game.hands)
    }

    @Test fun anOfferThatEnds() {
        val game = offered()
        game.accept(1)
        val old = game.offer!!.answers[0].id
        game.refuse(1)
        assertFalse("a player can change an answer until it is chosen", game.choose(old))
        assertTrue(game.withdraw())
        assertFalse("nobody can accept after that", game.accept(1))
        game.offer(cards(1, 0, 0, 0, 0), cards(0, 0, 0, 0, 1))
        assertTrue(game.endTurn())
        assertEquals("the end of the turn ends the offer", null, game.offer)
        assertEquals(listOf(cards(2, 0, 0, 0, 0), cards(0, 0, 0, 1, 2), cards(0, 0, 3, 0, 0)), game.hands)
    }

    @Test fun aGameComesBackFromItsText() {
        val game = offered()
        game.counter(2, cards(0, 0, 2, 0, 0), cards(1, 0, 0, 0, 0))
        game.refuse(1)
        game.changes[1] = Change(0, cards(0, 1, 0, 0, 0), cards(1, 0, 0, 0, 0))
        val copy = gameFrom(game.state())
        assertEquals(game.state(), copy.state())
        assertEquals(game.offer, copy.offer)
        assertEquals(game.hands, copy.hands)
    }

    @Test fun wholeGames() {
        val turns = mutableListOf<Int>()
        var trades = 0
        repeat(400) { index ->
            val random = Random(index)
            val table = Table()
            val count = 3 + index % 2
            repeat(count) { table.act("sit:$it") }
            table.act("start")
            val bot = Bot(random, isWild = index % 4 > 1)
            var ends = 0
            var steps = 0
            while (table.game.phase != Phase.OVER) {
                assertTrue("game $index does not end", steps++ < 1_000_000)
                val (player, command) = bot.step(table.game)
                if (command.startsWith("end")) ends++
                if (command.startsWith("choose")) trades++
                assertEquals("game $index refuses $command", Result.DONE, table.act("play:$player:$command"))
                assertSound(table.game, "game $index after $command")
            }
            assertTrue(table.game.points(table.game.turn) >= 10)
            turns += ends
        }
        turns.sort()
        println("400 games, ${turns.first()} to ${turns.last()} turns, median ${turns[200]}, $trades trades between players")
        assertTrue(trades > 1000)
    }

    private fun assertSound(game: Game, what: String) {
        for (resource in 0..4) assertTrue(what, game.supply(resource) >= 0 && game.hands.all { it[resource] >= 0 })
        for (player in 0 until game.players) for (kind in Kind.entries) assertTrue(what, game.left(player, kind) >= 0)
        assertTrue(what, game.phase == Phase.OVER || game.waiting().isNotEmpty())
    }
}
