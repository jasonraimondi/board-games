package pokemon

import kotlinx.serialization.encodeToString
import org.junit.Assert.*
import org.junit.Test

class HaymakerTest {
    private val names = listOf("Haymaker", "Zap!")
    private val potions = listOf(mixed("20 7 6 35 58 78 80 90 90 81 74 96 96 96 100 100 97 97", "102"), BOOK.deck("Haymaker"))

    private fun attacks(pokemon: String, energy: String) = Table(9, 0, decks = names) { a, b ->
        listOf(a.side(a.pokemon(1, pokemon, energy)), b.side(b.pokemon(2, "58")))
    }.keys(0).filter { it.startsWith("attack") }

    private fun retreats(pokemon: String, energy: String) = Table(9, 0, decks = names) { a, b ->
        listOf(a.side(a.pokemon(1, pokemon, energy), a.pokemon(3, "27")), b.side(b.pokemon(2, "58")))
    }.keys(0).filter { it.startsWith("retreat") }

    private fun board(table: Table) = boardView(emptyList(), table.game, null)
    private fun phone(table: Table, player: Int) = phoneView(player, emptyList(), table.game, null)

    @Test fun aDoubleColorlessPaysTwoColorlessButNoTypedCost() {
        assertEquals(emptyList<String>(), attacks("20", "96 96"))
        assertEquals(listOf("attack:0", "attack:1"), attacks("20", "100 96"))
        assertEquals(listOf("attack:0"), attacks("7", "97 96"))
        assertEquals(listOf("attack:0", "attack:1"), attacks("7", "97 97 96"))
        assertEquals(listOf("attack:0"), attacks("27", "96"))
        assertEquals(listOf("attack:0", "attack:1"), attacks("27", "96 97"))
    }

    @Test fun retreatStopsAsSoonAsTheCostIsCovered() {
        assertEquals(listOf("retreat:3:Fighting,Fighting", "retreat:3:Fighting,Colorless2", "retreat:3:Colorless2"), retreats("7", "97 97 96"))
        assertEquals(listOf("retreat:3:Colorless2"), retreats("7", "96 96"))
        assertEquals(listOf("retreat:3:Fighting", "retreat:3:Colorless2"), retreats("27", "97 96"))
        assertEquals(emptyList<String>(), retreats("7", "97"))
        assertEquals(listOf("Lightning,Lightning", "Lightning,Fighting", "Lightning,Colorless2", "Fighting,Fighting", "Fighting,Colorless2", "Colorless2")
            .map { "retreat:3:$it" }, retreats("7", "97 97 100 100 96"))
    }

    @Test fun aRetreatDiscardsTheChosenCardOnly() {
        val table = Table(9, 0, decks = names) { a, b ->
            listOf(a.side(a.pokemon(1, "7", "97 97 96"), a.pokemon(3, "27"), discard = ""), b.side(b.pokemon(2, "58")))
        }
        table.choose(0, "retreat:3:Colorless2")
        assertEquals(listOf("97", "97"), table.numbers(table.side(0).bench.single().energy))
        assertEquals(listOf("96"), table.numbers(table.side(0).discard))
    }

    @Test fun aDoubleColorlessIsTheOneEnergyCardOfTheTurn() {
        val table = Table(9, 0, decks = names) { a, b ->
            listOf(a.side(a.pokemon(1, "7", "97"), hand = "96 97"), b.side(b.pokemon(2, "58")))
        }
        table.play(0, "96", 1)
        assertEquals(emptyList<String>(), table.plays(0, "97"))
        assertEquals(mapOf("Fighting" to 1, "Colorless2" to 1), board(table).table!!.sides[0].active!!.energy)
    }

    @Test fun removalTakesADoubleColorlessAsOneCard() {
        val table = Table(9, 1, decks = names.reversed()) { a, b ->
            listOf(a.side(a.pokemon(1, "58", "100")), b.side(b.pokemon(2, "7", "97 96"), hand = "92 92 92"))
        }
        table.play(1, "92", 1)
        assertEquals(emptyList<Int>(), table.active(0).energy)
        val other = Table(9, 0, decks = listOf("Blackout", "Haymaker")) { a, b ->
            listOf(a.side(a.pokemon(1, "52", "97"), hand = "92 92"), b.side(b.pokemon(2, "7", "97 96 96"), discard = ""))
        }
        other.play(0, "92", 2)
        assertEquals(listOf("energy:2:Fighting", "energy:2:Colorless2"), other.keys(0))
        assertEquals(other.keys(0), board(other).asks.single().options.map { it.key })
        other.choose(0, "energy:2:Colorless2")
        assertEquals(listOf("97", "96"), other.numbers(other.active(1).energy))
    }

    @Test fun superEnergyRemovalTakesTwoCardsAlsoTwoDoublesAndMayBePaidWithOne() {
        val table = Table(9, 0, decks = listOf("Haymaker", "Haymaker")) { a, b ->
            listOf(a.side(a.pokemon(1, "7", "97 96"), hand = "79", discard = ""), b.side(b.pokemon(2, "7", "97 96 96"), discard = ""))
        }
        table.play(0, "79", 1)
        table.choose(0, "energy:1:Colorless2")
        assertEquals(listOf("", ":Fighting", ":Colorless2", ":Fighting,Colorless2", ":Colorless2,Colorless2").map { "energies:2$it" }, table.keys(0))
        table.choose(0, "energies:2:Colorless2,Colorless2")
        assertEquals(listOf("97"), table.numbers(table.active(1).energy))
        assertEquals(listOf("97"), table.numbers(table.active(0).energy))
        assertEquals(listOf("79", "96"), table.numbers(table.side(0).discard))
    }

    @Test fun superPotionMayBePaidWithADoubleColorless() {
        val table = Table(9, 0, halves = potions) { a, b ->
            listOf(a.side(a.pokemon(1, "7", "97 96", damage = 50), hand = "90", discard = ""), b.side(b.pokemon(2, "7")))
        }
        table.play(0, "90", 1)
        table.choose(0, "energy:1:Colorless2")
        assertEquals(10, table.active(0).damage)
        assertEquals(listOf("97"), table.numbers(table.active(0).energy))
    }

    @Test fun energyRetrievalTakesBackBasicEnergyOnly() {
        fun retrieving(discard: String) = Table(9, 0, decks = names) { a, b ->
            listOf(a.side(a.pokemon(1, "7"), hand = "81 88", discard = discard), b.side(b.pokemon(2, "58")))
        }
        val table = retrieving("96 97 91 100")
        table.play(0, "81")
        table.choose(0, "card:${table.inHand(0, "88")}")
        assertEquals(listOf("97", "100"), table.state.asks.single().options.map { table.numbers(listOf((it as PickCard).card)).single() })
        val none = retrieving("96")
        assertEquals(listOf(false), none.state.asks.single().options.filterIsInstance<Play>().filter { it.card == none.inHand(0, "81") }.map { it.effect })
    }

    @Test fun psychicCountsADoubleColorlessAsOneCard() {
        val table = Table(9, 1, decks = names) { a, b ->
            listOf(a.side(a.pokemon(1, "20", "96")), b.side(b.pokemon(2, "10", "101 101")))
        }
        table.choose(1, "attack:0")
        assertEquals(20, table.active(0).damage)
    }

    private fun thunderpunch(heads: Boolean, defender: String = "10", hand: String = ""): Table =
        Table(9, 0, Script(heads), names) { a, b ->
            listOf(a.side(a.pokemon(1, "20", "100 97"), hand = hand), b.side(b.pokemon(2, defender), b.pokemon(3, "58")))
        }

    @Test fun thunderpunchFlipsOneCoinForMoreDamageOrForItsOwn() {
        val heads = thunderpunch(true)
        heads.choose(0, "attack:1")
        assertEquals(listOf(0, 40), listOf(heads.active(0).damage, heads.active(1).damage))
        val tails = thunderpunch(false)
        tails.choose(0, "attack:1")
        assertEquals(listOf(10, 30), listOf(tails.active(0).damage, tails.active(1).damage))
        assertEquals(1, tails.state.events.count { it.kind == Happening.Coins })
    }

    @Test fun plusPowerDoesNotAddToTheDamageToElectabuzz() {
        val table = thunderpunch(false, hand = "84")
        table.play(0, "84")
        table.choose(0, "attack:1")
        assertEquals(listOf(10, 40), listOf(table.active(0).damage, table.active(1).damage))
    }

    @Test fun weaknessDoublesTheTenAddedOnHeadsToo() {
        val table = Table(9, 0, Script(true), listOf("Haymaker", "Overgrowth")) { a, b ->
            listOf(a.side(a.pokemon(1, "20", "100 97")), b.side(b.pokemon(2, "65 64"), b.pokemon(3, "44")))
        }
        table.choose(0, "attack:1")
        assertEquals(listOf(Kind.Prize, Kind.Replace), table.state.asks.map { it.kind })
        assertEquals(listOf(80), table.state.events.filter { it.kind == Happening.Damage }.map { it.amount })
    }

    @Test fun defenderStopsTheDamageThatThunderpunchDoesToElectabuzz() {
        val table = Table(9, 0, Script(false), halves = potions) { a, b ->
            listOf(a.side(a.pokemon(1, "20", "100 97"), hand = "80"), b.side(b.pokemon(2, "20")))
        }
        table.play(0, "80", 1)
        table.choose(0, "attack:1")
        assertEquals(listOf(0, 30), listOf(table.active(0).damage, table.active(1).damage))
    }

    @Test fun thundershockParalyzesOnHeads() {
        for (heads in listOf(true, false)) {
            val table = Table(9, 0, Script(heads), names) { a, b -> listOf(a.side(a.pokemon(1, "20", "100")), b.side(b.pokemon(2, "10"))) }
            table.choose(0, "attack:0")
            assertEquals(10, table.active(1).damage)
            assertEquals(if (heads) Condition.Paralyzed else null, table.active(1).condition)
        }
    }

    private fun finding(hand: String, discard: String) = Table(9, 0, decks = names) { a, b ->
        listOf(a.side(a.pokemon(1, "7"), hand = hand, discard = discard), b.side(b.pokemon(2, "58")))
    }

    @Test fun itemFinderCostsTwoCardsAndTakesATrainerFromTheDiscardPile() {
        val table = finding("74 97 91 100", "88 97 88 20")
        table.play(0, "74")
        assertEquals(listOf(0 to Kind.Discard), table.kinds())
        assertEquals(emptyList<OptionView>(), board(table).asks.single().options)
        table.choose(0, "card:${table.inHand(0, "97")}", "card:${table.inHand(0, "91")}")
        assertEquals(listOf(0 to Kind.Find), table.kinds())
        assertEquals("a Trainer just paid counts, Item Finder itself does not", listOf("88", "91"), board(table).asks.single().options.map { it.card })
        assertEquals(listOf("88", "91"), phone(table, 0).ask!!.options.map { it.card })
        assertNull(phone(table, 1).ask)
        table.choose(0, table.keys(0)[1])
        assertEquals(listOf("100", "91"), table.numbers(table.side(0).hand))
        assertEquals(listOf("88", "97", "88", "20", "74", "97"), table.numbers(table.side(0).discard))
        assertEquals("91", table.state.events.single { it.kind == Happening.Retrieve }.card)
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun itemFinderMayTakeAnotherItemFinder() {
        val table = finding("74 97 100", "74")
        table.play(0, "74")
        table.choose(0, "card:${table.inHand(0, "97")}", "card:${table.inHand(0, "100")}")
        table.choose(0, table.keys(0).single())
        assertEquals(listOf("74"), table.numbers(table.side(0).hand))
    }

    @Test fun itemFinderNeedsATrainerInTheDiscardPileAndTwoOtherCards() {
        assertEquals(emptyList<String>(), finding("74 97 91", "97 20").plays(0, "74"))
        assertEquals(emptyList<String>(), finding("74 97", "88").plays(0, "74"))
        assertEquals(listOf(""), finding("74 97 91", "88").plays(0, "74"))
    }

    @Test fun scoopUpReturnsOnlyTheBasicAndIsNoKnockOut() {
        val table = Table(9, 0, halves = potions) { a, b -> listOf(
            a.side(a.pokemon(1, "7"), a.pokemon(3, "35 6", "102 96", damage = 90).copy(defenders = a.take("80")), hand = "78", discard = ""),
            b.side(b.pokemon(2, "7")))
        }
        table.play(0, "78", 3)
        assertEquals(listOf("35"), table.numbers(table.side(0).hand))
        assertEquals(listOf("78", "102", "96", "80", "6"), table.numbers(table.side(0).discard))
        assertEquals(emptyList<InPlay>(), table.side(0).bench)
        assertEquals(6, table.side(1).prizes.count { it != null })
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        table.play(0, "35")
        val again = table.side(0).bench.single()
        assertEquals(listOf(100, 0, 9), listOf(again.id, again.damage, again.enteredTurn))
        assertWholeDecks(table.state)
    }

    @Test fun scoopUpOnTheActiveAsksForANewOneBeforeTheTurnGoesOn() {
        val table = Table(9, 0, decks = names) { a, b -> listOf(
            a.side(a.pokemon(1, "20", "96").copy(condition = Condition.Paralyzed), a.pokemon(3, "27"), a.pokemon(4, "7", "97"), hand = "78"),
            b.side(b.pokemon(2, "58")))
        }
        table.play(0, "78", 1)
        assertEquals(listOf(0 to Kind.Replace), table.kinds())
        assertEquals(listOf("pokemon:3", "pokemon:4"), table.keys(0))
        table.choose(0, "pokemon:4")
        assertEquals(4, table.active(0).id)
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertTrue("attack:0" in table.keys(0))
        assertEquals(9, table.state.turn)
    }

    @Test fun scoopUpOnTheLastPokemonLosesAndOnlyItsOwnerIsWarned() {
        val table = Table(9, 0, decks = names) { a, b ->
            listOf(a.side(a.pokemon(1, "20"), hand = "78 97"), b.side(b.pokemon(2, "58")))
        }
        assertEquals(mapOf("78" to true, "97" to false),
            phone(table, 0).ask!!.options.filter { it.card != null }.associate { it.card to it.loses })
        fun aimed(number: String) = Aim(1, 0, table.state.asks.single().id, table.inHand(0, number))
            .let { json.encodeToString(boardView(emptyList(), table.game, it)) to json.encodeToString(phoneView(1, emptyList(), table.game, it)) }
        assertEquals("Board and the other phone cannot tell the two cards apart", aimed("97"), aimed("78"))
        table.play(0, "78", 1)
        assertEquals(Result(1, listOf(Reason.NoPokemon)), table.state.result)
        assertEquals(6, table.side(1).prizes.count { it != null })
        assertWholeDecks(table.state)
    }
}
