package pokemon

import org.junit.Assert.*
import org.junit.Test

class GameTest {
    private fun events(table: Table, vararg kinds: Happening) = table.state.events.filter { it.kind in kinds }

    @Test fun slapDoublesAgainstWeakCharmander() {
        val table = Table(5, 0) { a, b -> listOf(a.side(a.pokemon(1, "65", "102")), b.side(b.pokemon(2, "46"))) }
        table.choose(0, "attack:0")
        assertEquals(40, table.active(1).damage)
        assertEquals(10, boardView(emptyList(), table.game, null).table!!.sides[1].active!!.left)
        assertEquals(0, table.active(0).damage)
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertEquals(6, table.state.turn)
        assertEquals(
            listOf(Event(1, Happening.Attack, 0, pokemon = 1, text = "Slap"),
                Event(2, Happening.Damage, 1, pokemon = 2, amount = 40, text = "attack"),
                Event(3, Happening.Turn, 1, amount = 6), Event(4, Happening.Draw, 1, amount = 1)),
            table.state.events)
    }

    @Test fun flareIsNotDoubledAgainstStaryu() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "65")), b.side(b.pokemon(2, "28", "98 99"))) }
        table.choose(1, "attack:0")
        assertEquals(20, table.active(0).damage)
        assertEquals(20, boardView(emptyList(), table.game, null).table!!.sides[0].active!!.left)
    }

    @Test fun dragonRageKnocksOutArcanineAndBothChoicesAreOpenTogether() {
        for (prizeFirst in listOf(true, false)) {
            val table = Table(9, 0) { a, b -> listOf(
                a.side(a.pokemon(1, "35 6", "102 102 102")),
                b.side(b.pokemon(2, "28 23", "98 98"), b.pokemon(3, "46"), b.pokemon(4, "55", "99")))
            }
            val prize = table.side(0).prizes[4]!!
            val discarded = table.side(1).discard.size
            table.choose(0, "attack:0")
            assertEquals(100, events(table, Happening.Damage).single().amount)
            assertEquals(listOf(Event(3, Happening.KnockOut, 1, pokemon = 2, card = "23")), events(table, Happening.KnockOut))
            assertEquals(listOf("98", "98", "28", "23"), numbers(table.side(1).discard).drop(discarded))
            assertNull(table.side(1).active)
            assertEquals(setOf(0 to Kind.Prize, 1 to Kind.Replace), table.kinds().toSet())
            assertEquals(List(6) { "prize:$it" }, table.keys(0))
            assertEquals(listOf("pokemon:3", "pokemon:4"), table.keys(1))

            if (prizeFirst) table.choose(0, "prize:4")
            table.choose(1, "pokemon:4")
            if (!prizeFirst) table.choose(0, "prize:4")
            assertEquals(4, table.active(1).id)
            assertEquals(listOf(3), table.side(1).bench.map { it.id })
            assertEquals(listOf(4), table.side(0).prizes.indices.filter { table.side(0).prizes[it] == null })
            assertTrue(prize in table.side(0).hand)
            assertEquals(listOf(1 to Kind.Menu), table.kinds())
            assertWholeDecks(table.state)
        }
    }

    @Test fun damageStaysAndAddsUpToAKnockOut() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44", "99 99")), b.side(b.pokemon(2, "66", damage = 30), b.pokemon(3, "46")))
        }
        table.choose(0, "attack:0")
        assertEquals(listOf(0 to Kind.Prize, 1 to Kind.Replace), table.kinds())
    }

    @Test fun nobodyEvolvesOnTheirFirstTurn() {
        val table = Table(1, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), hand = "64"), b.side(b.pokemon(2, "46"), hand = "24"))
        }
        assertEquals(emptyList<String>(), table.plays(0, "64"))
        table.choose(0, "end")
        assertEquals(emptyList<String>(), table.plays(1, "24"))
        table.choose(1, "end")
        assertEquals(listOf("1"), table.plays(0, "64"))
        table.choose(0, "end")
        assertEquals(listOf("2"), table.plays(1, "24"))
    }

    @Test fun aBasicPlayedThisTurnEvolvesNextTurn() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44"), hand = "65 64"), b.side(b.pokemon(2, "46")))
        }
        assertEquals(emptyList<String>(), table.plays(0, "64"))
        table.play(0, "65")
        assertEquals(listOf(100), table.side(0).bench.map { it.id })
        assertEquals(emptyList<String>(), table.plays(0, "64"))
        table.choose(0, "end")
        table.choose(1, "end")
        assertEquals(listOf("100"), table.plays(0, "64"))
    }

    @Test fun evolvingKeepsDamageAndEnergyAndHappensOncePerTurn() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44"), a.pokemon(3, "69", "99", damage = 30).copy(poisoned = true, condition = Condition.Confused, shieldUntil = 9),
                a.pokemon(5, "69"), hand = "33 17"),
            b.side(b.pokemon(2, "46")))
        }
        assertEquals(emptyList<String>(), table.plays(0, "17"))
        assertEquals(listOf("3", "5"), table.plays(0, "33"))
        table.play(0, "33", 3)
        val kakuna = table.side(0).bench[0]
        assertEquals(listOf("69", "33"), numbers(kakuna.stack))
        assertEquals(listOf("99"), numbers(kakuna.energy))
        assertEquals(listOf<Any?>(3, 30, null, false, null),
            listOf(kakuna.id, kakuna.damage, kakuna.condition, kakuna.poisoned, kakuna.shieldUntil))
        assertEquals(listOf(Event(1, Happening.Evolve, 0, pokemon = 3, card = "33")), table.state.events)
        assertEquals(emptyList<String>(), table.plays(0, "17"))
        table.choose(0, "end")
        table.choose(1, "end")
        assertEquals(listOf("3"), table.plays(0, "17"))
    }

    @Test fun retreatingGyaradosPaysThreeOfFourEnergy() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "35 6", "102 102 102 102", damage = 50).copy(poisoned = true), a.pokemon(3, "44"), a.pokemon(4, "65", "102")),
            b.side(b.pokemon(2, "46")))
        }
        val discarded = table.side(0).discard.size
        assertEquals(listOf("retreat:3:Water,Water,Water", "retreat:4:Water,Water,Water"), table.keys(0).filter { it.startsWith("retreat") })
        table.choose(0, "retreat:4:Water,Water,Water")
        assertEquals(4, table.active(0).id)
        assertEquals(listOf(3, 1), table.side(0).bench.map { it.id })
        val gyarados = table.side(0).bench[1]
        assertEquals(listOf("102"), numbers(gyarados.energy))
        assertEquals(50, gyarados.damage)
        assertFalse(gyarados.poisoned)
        assertEquals(List(3) { "102" }, numbers(table.side(0).discard).drop(discarded))
        assertEquals(listOf(Happening.Retreat, Happening.Discard, Happening.Discard, Happening.Discard, Happening.Active),
            table.state.events.map { it.kind })
        assertTrue("attack:0" in table.keys(0))
        table.choose(0, "retreat:3:Water")
        assertEquals(3, table.active(0).id)
        assertWholeDecks(table.state)
    }

    @Test fun everyWayToPayForARetreatIsOfferedOnce() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "44")),
            b.side(b.pokemon(2, "66", "98 99 98"), b.pokemon(3, "46")))
        }
        assertEquals(listOf("retreat:3:Grass,Fire", "retreat:3:Fire,Fire"), table.keys(1).filter { it.startsWith("retreat") })
        table.choose(1, "retreat:3:Grass,Fire")
        assertEquals(listOf("98"), numbers(table.side(1).bench.single().energy))
    }

    @Test fun beedrillRetreatsForFree() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "69 33 17"), a.pokemon(3, "44")), b.side(b.pokemon(2, "46")))
        }
        assertEquals(listOf("retreat:3", "end"), table.keys(0))
    }

    @Test fun oneEnergyPerTurnOnAnyOwnPokemon() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44"), a.pokemon(3, "65"), hand = "99 102"), b.side(b.pokemon(2, "46")))
        }
        assertEquals(listOf("1", "3"), table.plays(0, "99"))
        table.play(0, "102", 3)
        assertEquals(listOf("102"), numbers(table.side(0).bench.single().energy))
        assertEquals(listOf(Event(1, Happening.Attach, 0, pokemon = 3, card = "102")), table.state.events)
        assertEquals(emptyList<String>(), table.plays(0, "99"))
        table.choose(0, "end")
        table.choose(1, "end")
        assertEquals(listOf("1", "3"), table.plays(0, "99"))
    }

    @Test fun theMenuIsExactlyTheLegalActions() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30", "99 99 102"), a.pokemon(3, "65"), a.pokemon(4, "35"), hand = "99 64 6 17 44 94 91 95"),
            b.side(b.pokemon(2, "46")))
        }
        val (grass, starmie, gyarados, _, bulbasaur) = table.side(0).hand
        val (potion, bill, switch) = table.side(0).hand.takeLast(3)
        assertEquals(
            listOf("play:$grass:1", "play:$grass:3", "play:$grass:4", "play:$starmie:3", "play:$gyarados:4", "play:$bulbasaur",
                "play:$potion:1", "play:$potion:3", "play:$potion:4", "play:$bill", "play:$switch:3", "play:$switch:4",
                "attack:0", "retreat:3:Grass", "retreat:3:Water", "retreat:4:Grass", "retreat:4:Water", "end").sorted(),
            table.keys(0).sorted())
    }

    @Test fun attacksNeedTheirEnergy() {
        fun attacks(stack: String, energy: String) = Table(5, 0) { a, b ->
            listOf(a.side(a.pokemon(1, stack, energy)), b.side(b.pokemon(2, "46")))
        }.keys(0).filter { it.startsWith("attack") }
        assertEquals(listOf("attack:0"), attacks("44 30", "99 102 102"))
        assertEquals(emptyList<String>(), attacks("44 30", "102 102 102"))
        assertEquals(emptyList<String>(), attacks("44 30", "99 102"))
        assertEquals(listOf("attack:0", "attack:1"), attacks("44 30", "99 99 99"))
        assertEquals(listOf("attack:0", "attack:1"), attacks("69 33", "99 99"))
        assertEquals(listOf("attack:0"), attacks("69 33", "99 102"))
        assertEquals(listOf("attack:1"), attacks("65 64", "102 99 99"))
        assertEquals(listOf("attack:0"), attacks("69 33 17", "102 99 99"))
    }

    @Test fun aFullBenchTakesNoMoreBasics() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44"), *Array(4) { a.pokemon(10 + it, "65") }, hand = "35 69"), b.side(b.pokemon(2, "46")))
        }
        assertEquals(listOf(""), table.plays(0, "69"))
        table.play(0, "35")
        assertEquals(5, table.side(0).bench.size)
        assertEquals(emptyList<String>(), table.plays(0, "69"))
    }

    @Test fun lastPokemonKnockedOutWinsWithPrizesLeft() {
        val table = Table(9, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102"), prizes = 4), b.side(b.pokemon(2, "46", damage = 10)))
        }
        table.choose(0, "attack:0")
        assertEquals(Result(0, listOf(Reason.NoPokemon)), table.state.result)
        assertEquals(emptyList<Ask>(), table.state.asks)
        assertEquals(Phase.Over, table.state.phase)
        assertEquals(4, table.side(0).prizes.filterNotNull().size)
        assertEquals(Happening.Win to 0, table.state.events.last().let { it.kind to it.player })
        assertWholeDecks(table.state)
    }

    @Test fun lastPrizeWinsBeforePoisonAndWithoutAnyChoice() {
        val table = Table(9, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102", damage = 30).copy(poisoned = true), prizes = 1),
            b.side(b.pokemon(2, "46", damage = 10), b.pokemon(3, "28")))
        }
        table.choose(0, "attack:0")
        assertEquals(Result(0, listOf(Reason.Prizes)), table.state.result)
        assertEquals(List(6) { null }, table.side(0).prizes)
        assertEquals(1, table.side(0).hand.size)
        assertEquals(30, table.active(0).damage)
        assertEquals(emptyList<Ask>(), table.state.asks)
    }

    @Test fun emptyDeckAtTheStartOfATurnLoses() {
        val table = Table(9, 0) { a, b -> listOf(a.side(a.pokemon(1, "65")), b.side(b.pokemon(2, "46"), deck = 1)) }
        table.choose(0, "end")
        assertEquals(0, table.side(1).deck.size)
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        table.choose(1, "end")
        table.choose(0, "end")
        assertEquals(Result(0, listOf(Reason.EmptyDeck)), table.state.result)
        assertEquals(emptyList<Ask>(), table.state.asks)
    }

    @Test fun poisonHurtsBothAfterEachTurnAndParalysisEndsAfterItsOwnersTurn() {
        val table = Table(9, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65").copy(poisoned = true)),
            b.side(b.pokemon(2, "46").copy(poisoned = true, condition = Condition.Paralyzed)))
        }
        table.choose(0, "end")
        assertEquals(listOf(10, 10), listOf(0, 1).map { table.active(it).damage })
        assertEquals(Condition.Paralyzed, table.active(1).condition)
        table.choose(1, "end")
        assertEquals(listOf(20, 20), listOf(0, 1).map { table.active(it).damage })
        assertNull(table.active(1).condition)
        assertEquals(listOf(Event(7, Happening.Cure, 1, pokemon = 2, text = "Paralyzed")), events(table, Happening.Cure))
    }

    private fun bothPoisoned(prizes: Pair<Int, Int> = 6 to 6, bench: Boolean = false, chance: Chance = Script()) = Table(9, 0, chance) { a, b ->
        listOf(
            a.side(a.pokemon(1, "65", damage = 30).copy(poisoned = true),
                *if (bench) arrayOf(a.pokemon(3, "44")) else emptyArray(), prizes = prizes.first),
            b.side(b.pokemon(2, "46", damage = 40).copy(poisoned = true),
                *if (bench) arrayOf(b.pokemon(4, "28")) else emptyArray(), prizes = prizes.second))
    }

    @Test fun afterADoubleKnockOutTheNextPlayerChoosesFirst() {
        val table = bothPoisoned(bench = true)
        table.choose(0, "end")
        for ((ask, pick) in listOf((1 to Kind.Prize) to "prize:0", (1 to Kind.Replace) to "pokemon:4",
            (0 to Kind.Prize) to "prize:0", (0 to Kind.Replace) to "pokemon:3")) {
            assertEquals(listOf(ask), table.kinds())
            table.choose(ask.first, pick)
        }
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertEquals(10, table.state.turn)
    }

    @Test fun twoWinConditionsBeatOne() {
        val table = bothPoisoned(prizes = 3 to 1)
        table.choose(0, "end")
        assertEquals(Result(1, listOf(Reason.Prizes, Reason.NoPokemon)), table.state.result)
    }

    @Test fun equalWinsStartSuddenDeathWithOnePrize() {
        for ((prizes, bench) in listOf((6 to 6) to false, (1 to 1) to true, (1 to 1) to false)) {
            val chance = Script(true, tops = listOf("65 102 99 99 99 99 99", "46 98 98 98 98 98 98"))
            val table = bothPoisoned(prizes, bench, chance)
            val menu = table.state.asks.single().id
            table.choose(0, "end")
            assertNull(table.state.result)
            assertEquals(listOf(Phase.Setup, 0), table.state.let { listOf(it.phase, it.turn) })
            assertEquals(Happening.SuddenDeath, table.state.events.last().kind)
            assertEquals(listOf(0 to Kind.Active, 1 to Kind.Active), table.kinds())
            assertTrue(table.state.asks.all { it.id > menu })
            assertWholeDecks(table.state)

            for (player in 0..1) {
                table.choose(player, table.keys(player).single())
                table.choose(player)
            }
            assertEquals(listOf(1, 1), table.state.sides.map { it.prizes.size })
            assertEquals(listOf(51, 52), table.state.sides.map { it.deck.size })
            assertEquals(listOf(1, 0), table.state.let { listOf(it.turn, it.player) })
            chance.assertUsedUp()

            table.play(0, "102", table.active(0).id)
            table.choose(0, "attack:0")
            assertEquals(40, table.active(1).damage)
        }
    }

    @Test fun refusedAnswersChangeNothing() {
        val table = Table(5, 0) { a, b -> listOf(a.side(a.pokemon(1, "65", "102")), b.side(b.pokemon(2, "46"))) }
        val before = table.state
        val menu = before.asks.single().id
        for ((ask, player, picks) in listOf(
            Triple(menu, 1, listOf("end")), Triple(menu + 1, 0, listOf("end")), Triple(menu, 0, listOf("attack:1")),
            Triple(menu, 0, emptyList()), Triple(menu, 0, listOf("attack:0", "end")))) {
            assertFalse(table.game.answer(ask, player, picks))
            assertEquals(before, table.state)
        }
        table.choose(0, "end")
        assertEquals(before.step + 1, table.state.step)
        assertFalse(table.game.answer(menu, 0, listOf("end")))
    }
}
