package pokemon

import org.junit.Assert.*
import org.junit.Test

/** The cards of Zap! (player 0) and Blackout (player 1). */
class NewDecksTest {
    private val decks = listOf("Zap!", "Blackout")

    private fun table(turn: Int, vararg flips: Boolean, tops: List<String> = emptyList(), with: List<String> = decks, sides: (Half, Half) -> List<Side>) =
        Table(turn, if (turn % 2 == 1) 0 else 1, Script(*flips, tops = tops, dealt = with.flatMap(BOOK::deck)), with, sides = sides)

    /** Zap!'s Active 1 meets Blackout's Active 2. Player 0 has the turn. */
    private fun zap(near: String, energy: String, far: String, vararg flips: Boolean, farEnergy: String = "",
                    edit: InPlay.() -> InPlay = { this }, other: InPlay.() -> InPlay = { this }) = table(9, *flips) { a, b ->
        listOf(a.side(a.pokemon(1, near, energy).edit()), b.side(b.pokemon(2, far, farEnergy).other()))
    }

    /** The same places, with Blackout's turn. */
    private fun blackout(far: String, energy: String, near: String, vararg flips: Boolean, nearEnergy: String = "",
                         edit: InPlay.() -> InPlay = { this }, other: InPlay.() -> InPlay = { this }) = table(10, *flips) { a, b ->
        listOf(a.side(a.pokemon(1, near, nearEnergy).other()), b.side(b.pokemon(2, far, energy).edit()))
    }

    private fun Table.damage() = listOf(active(0).damage, active(1).damage)
    private fun Table.attack(index: Int) = also { choose(state.player, "attack:$index") }
    private fun Table.end() = also { choose(state.player, "end") }
    private fun Table.moves() = keys(state.player).filter { it.startsWith("attack") || it.startsWith("retreat") }
    private fun Table.view(player: Int) = boardView(emptyList(), game, null).table!!.sides[player]
    private fun Table.happened(kind: Happening) = state.events.filter { it.kind == kind }
    private fun Table.flips() = happened(Happening.Coins).map { Triple(it.player, it.text, it.coins) }
    private fun Table.hits() = happened(Happening.Damage).map { Triple(it.pokemon, it.amount, it.text) }
    private fun asleep(pokemon: InPlay) = pokemon.copy(condition = Condition.Asleep)
    private fun confused(pokemon: InPlay) = pokemon.copy(condition = Condition.Confused)

    // Asleep

    @Test fun hypnosisPutsToSleepAndACoinIsFlippedAfterEachTurnUntilHeads() {
        val table = zap("50 29", "101", "52", false, false, true, farEnergy = "97").attack(0)
        assertEquals(Condition.Asleep, table.active(1).condition)
        assertEquals(listOf(Triple(1, "Asleep", listOf(false))), table.flips())
        assertEquals(listOf(0, 0), table.damage())
        assertEquals(emptyList<String>(), table.moves())
        table.end()
        assertEquals(Condition.Asleep, table.active(1).condition)
        table.end()
        assertNull(table.active(1).condition)
        assertEquals("Asleep", table.happened(Happening.Cure).single().text)
        assertEquals(listOf("attack:0"), table.moves())
    }

    @Test fun anAsleepPokemonMayWakeBeforeItsOwnTurn() {
        val table = zap("50 29", "101", "52", true, farEnergy = "97").attack(0)
        assertNull(table.active(1).condition)
        assertEquals(listOf("attack:0"), table.moves())
    }

    @Test fun anAsleepPokemonCannotRetreatButSwitchWakesIt() {
        val table = table(9) { a, b -> listOf(a.side(asleep(a.pokemon(1, "58", "100 100")), a.pokemon(3, "43"), hand = "95"), b.side(b.pokemon(2, "52"))) }
        assertEquals(emptyList<String>(), table.moves())
        table.play(0, "95", 3)
        assertNull(table.side(0).bench.single().condition)
    }

    @Test fun evolvingWakes() {
        val table = table(9) { a, b -> listOf(a.side(asleep(a.pokemon(1, "50", "101")), hand = "29"), b.side(b.pokemon(2, "52"))) }
        table.play(0, "29", 1)
        assertNull(table.active(0).condition)
        assertEquals(listOf("attack:0"), table.moves())
    }

    @Test fun sleepingGasNeedsHeads() {
        assertEquals(Condition.Asleep, zap("50", "101", "52", true, false).attack(0).active(1).condition)
        assertNull(zap("50", "101", "52", false).attack(0).active(1).condition)
    }

    @Test fun sleepReplacesParalysisButNotPoison() {
        val table = zap("50 29", "101", "52", false, other = { copy(condition = Condition.Paralyzed, poisoned = true) }).attack(0)
        assertEquals(Condition.Asleep, table.active(1).condition)
        assertTrue(table.active(1).poisoned)
        assertEquals(10, table.active(1).damage)
    }

    @Test fun bothSleepersFlipAndAPokemonKnockedOutByPoisonDoesNot() {
        val both = zap("58", "", "52", true, false, edit = ::asleep, other = ::asleep).end()
        assertEquals(listOf(Triple(0, "Asleep", listOf(true)), Triple(1, "Asleep", listOf(false))), both.flips())
        assertEquals(listOf(null, Condition.Asleep), listOf(both.active(0).condition, both.active(1).condition))
        val poisoned = zap("58", "", "52", other = { asleep(this).copy(damage = 40, poisoned = true) }).end()
        assertEquals(Result(0, listOf(Reason.NoPokemon)), poisoned.state.result)
    }

    @Test fun dreamEaterNeedsAnAsleepTarget() {
        assertEquals(listOf("attack:0"), zap("50 29", "101 101", "56").moves())
        assertEquals(listOf("attack:0"), zap("50 29", "101 101", "56", other = ::confused).moves())
        val table = zap("50 29", "101 101", "56", false, other = ::asleep)
        assertEquals(listOf("attack:0", "attack:1"), table.moves())
        assertEquals(50, table.attack(1).active(1).damage)
    }

    // Damage

    @Test fun resistanceTakesThirtyOffAfterWeaknessAndNeverHeals() {
        assertEquals(0, blackout("52", "97", "50 29").attack(0).active(0).damage)
        assertEquals(10, blackout("7", "97 97 97", "50 29").attack(1).active(0).damage)
        assertEquals(30, blackout("52 34", "97 97 97 97", "50 29").attack(1).active(0).damage)
        val jolt = zap("58", "100 100", "62", true).attack(1)
        assertEquals(listOf(0, 0), jolt.damage())
    }

    @Test fun plusPowerAddsNothingWhenResistanceStoppedTheDamage() {
        fun jab(attack: Int, energy: String) = table(10) { a, b -> listOf(a.side(a.pokemon(1, "50 29")), b.side(b.pokemon(2, "7", energy), hand = "84")) }
            .also { it.play(1, "84") }.attack(attack).active(0).damage
        assertEquals(0, jab(0, "97"))
        assertEquals(20, jab(1, "97 97 97"))
    }

    @Test fun psychicCountsTheEnergyCardsOnItsTarget() {
        assertEquals(10, zap("10", "101 101", "63").attack(0).active(1).damage)
        assertEquals(30, zap("10", "101 101", "63", farEnergy = "102 97").attack(0).active(1).damage)
        assertEquals(60, zap("10", "101 101", "52 34", farEnergy = "97 97").attack(0).active(1).damage)
    }

    @Test fun meditateCountsTheCountersOnItsTarget() {
        assertEquals(30, zap("31", "101 101 100", "63 42", other = { copy(damage = 10) }).attack(1).hits().single().second)
        assertEquals(80, zap("31", "101 101 100", "52 34", other = { copy(damage = 20) }).attack(1).hits().single().second)
        assertEquals(20, zap("31", "101 101 100", "63").attack(1).active(1).damage)
    }

    @Test fun doubleslapDoesTenForEachHeads() {
        assertEquals(20, zap("31", "101", "63", true, true).attack(0).active(1).damage)
        assertEquals(0, zap("31", "101", "63", false, false).attack(0).active(1).damage)
    }

    @Test fun karateChopLosesTenForEachCounterOnMachoke() {
        for ((damage, dealt) in listOf(0 to 50, 30 to 20, 50 to 0, 70 to 0))
            assertEquals("$damage", dealt, blackout("52 34", "97 97 97", "31", edit = { copy(damage = damage) }).attack(0).active(0).damage)
    }

    @Test fun submissionHurtsMachokeToo() {
        assertEquals(listOf(60, 20), blackout("52 34", "97 97 97 97", "31").attack(1).damage())
    }

    @Test fun thunderJoltHurtsPikachuOnlyOnTails() {
        val tails = zap("58", "100 100", "52", false).attack(1)
        assertEquals(listOf(10, 30), tails.damage())
        assertEquals("self", tails.hits().last().third)
        assertEquals(listOf(0, 30), zap("58", "100 100", "52", true).attack(1).damage())
        assertEquals(60, zap("58", "100 100", "63 42", true).attack(1).active(1).damage)
    }

    @Test fun confusionDamageCountsTheAttackersOwnWeaknessAndDefender() {
        assertEquals(listOf(40, 0), zap("10", "101 101", "56", false, edit = ::confused).attack(0).damage())
        val table = table(9, false) { a, b -> listOf(a.side(confused(a.pokemon(1, "10", "101 101")), hand = "80"), b.side(b.pokemon(2, "56"))) }
        table.play(0, "80", 1)
        assertEquals(listOf(20, 0), table.attack(0).damage())
    }

    @Test fun paralyzingAndConfusingAttacksNeedHeads() {
        for ((stack, energy, attack, condition) in listOf(
            listOf("43", "101", 0, Condition.Paralyzed), listOf("53", "100", 0, Condition.Paralyzed), listOf("49", "101 101", 1, Condition.Confused))) {
            val heads = zap(stack as String, energy as String, "56", true).attack(attack as Int)
            assertEquals(stack, condition, heads.active(1).condition)
            assertEquals(stack, 10, heads.active(1).damage)
            assertNull(stack, zap(stack, energy, "56", false).attack(attack).active(1).condition)
        }
        assertEquals(Condition.Paralyzed, blackout("63", "102", "58", true).attack(0).active(0).condition)
        assertNull(blackout("63", "102", "58", false).attack(0).active(0).condition)
    }

    @Test fun kadabrasRecoverPaysAPsychicEnergy() {
        val table = zap("43 32", "101 101", "52", edit = { copy(damage = 50) }).attack(0)
        assertEquals(0, table.active(0).damage)
        assertEquals(listOf("101"), table.numbers(table.active(0).energy))
        assertEquals("101", table.numbers(table.side(0).discard).last())
        assertWholeDecks(table.state)
    }

    // Protection

    private fun behindBarrier(far: String, energy: String, vararg flips: Boolean, hand: String = "") = table(9, *flips) { a, b ->
        listOf(a.side(a.pokemon(1, "10", "101 101 101"), a.pokemon(3, "58")), b.side(b.pokemon(2, far, energy), hand = hand))
    }.attack(1)

    @Test fun barrierCostsAPsychicEnergyAndStopsDamageAndEffectsForOneTurn() {
        val table = behindBarrier("63", "102", true, false)
        assertEquals(listOf("101", "101"), table.numbers(table.active(0).energy))
        assertEquals(listOf("Barrier"), table.view(0).active!!.effects)
        table.attack(0)
        assertEquals(0, table.active(0).damage)
        assertNull(table.active(0).condition)
        assertEquals(emptyList<String>(), table.view(0).active!!.effects)
        table.end().attack(0)
        assertEquals(10, table.active(0).damage)
    }

    @Test fun barrierDoesNotStopWhatAnAttackDoesToItsOwnSide() {
        assertEquals(listOf(0, 20), behindBarrier("52 34", "97 97 97 97").attack(1).damage())
        val table = behindBarrier("63", "102 102", true).attack(1)
        assertTrue(table.view(1).active!!.shielded)
    }

    @Test fun barrierStopsSandAttack() {
        val table = behindBarrier("62", "97").attack(0)
        assertEquals(emptyList<String>(), table.view(0).active!!.effects)
        table.attack(0)
        assertEquals(emptyList<Any>(), table.flips())
    }

    @Test fun barrierStopsLureButNotGustOfWind() {
        val lure = table(9, with = listOf("Zap!", "Brushfire")) { a, b -> listOf(
            a.side(a.pokemon(1, "10", "101 101"), a.pokemon(3, "58")), b.side(b.pokemon(2, "68 12", "98 98"))) }.attack(1)
        lure.attack(0)
        assertEquals(listOf(0 to Kind.Menu), lure.kinds())
        assertEquals(1, lure.active(0).id)

        val gust = behindBarrier("63", "102", hand = "93")
        gust.play(1, "93", 3)
        assertEquals(3, gust.active(0).id)
        assertEquals(emptyList<String>(), gust.view(0).bench.single().effects)
    }

    @Test fun withdrawStopsDamageButNotOtherEffects() {
        val table = blackout("63", "102 102", "58", true, true, nearEnergy = "100").attack(1)
        assertTrue(table.view(1).active!!.shielded)
        table.attack(0)
        assertEquals(0, table.active(1).damage)
        val bubble = table(10, true, true) { a, b -> listOf(a.side(a.pokemon(1, "43", "101")), b.side(b.pokemon(2, "63 42", "102 102"))) }
        bubble.attack(0).attack(0)
        assertEquals(0, bubble.active(1).damage)
        assertEquals(Condition.Paralyzed, bubble.active(1).condition)
        assertFalse(blackout("63 42", "102 102", "43", false).attack(0).view(1).active!!.shielded)
    }

    private fun hardened(near: String, energy: String, vararg flips: Boolean, hand: String = "", decks: List<String> = this.decks, far: InPlay.() -> InPlay = { this }) =
        table(10, *flips, with = decks) { a, b -> listOf(a.side(a.pokemon(1, near, energy), hand = hand), b.side(b.pokemon(2, "56", "97 97").far())) }.attack(1)

    @Test fun hardenStopsThirtyOrLessAndLetsMoreThroughInFull() {
        val thirty = hardened("58", "100 100", true)
        assertEquals(listOf("Harden"), thirty.view(1).active!!.effects)
        assertEquals(0, thirty.attack(1).active(1).damage)
        assertEquals(50, hardened("43 32", "101 101 101").attack(1).active(1).damage)
    }

    @Test fun hardenLastsOneTurnAndDoesNotStopEffects() {
        val table = hardened("43", "101", true, false).attack(0)
        assertEquals(0, table.active(1).damage)
        assertEquals(Condition.Paralyzed, table.active(1).condition)
        table.end().attack(0)
        assertEquals(10, table.active(1).damage)
    }

    @Test fun hardenCountsPlusPowerFirst() {
        for ((attack, dealt) in listOf(0 to 0, 1 to 50)) {
            val table = hardened("7", "97 97 97", hand = "84", decks = listOf("Blackout", "Blackout"))
            table.play(0, "84")
            assertEquals(dealt, table.attack(attack).active(1).damage)
        }
    }

    @Test fun hardenCountsWeaknessAndDefenderFirst() {
        fun vineWhip() = table(10, with = listOf("Overgrowth", "Blackout")) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30", "99 99 99")), b.side(b.pokemon(2, "56", "97 97")))
        }.also { it.attack(1) }.let { it.attack(0).active(1).damage }
        assertEquals(60, vineWhip())
        val (hitmonchan, onix) = listOf("7", "56").map { BOOK.cards.getValue(it) }
        assertEquals(40, attackDamage(40, hitmonchan, onix, hardened = true))
        assertEquals(0, attackDamage(40, hitmonchan, onix, defenders = 1, hardened = true))
    }

    // Defender

    @Test fun defenderTakesTwentyOffUntilTheEndOfTheOpponentsTurn() {
        val table = table(9) { a, b -> listOf(a.side(a.pokemon(1, "31"), a.pokemon(3, "58"), hand = "80", discard = ""),
            b.side(b.pokemon(2, "52 34", "97 97 97 97"))) }
        assertEquals(listOf("1", "3"), table.plays(0, "80"))
        table.play(0, "80", 1)
        assertEquals(1, table.view(0).active!!.defenders)
        assertEquals(emptyList<Int>(), table.side(0).discard)
        assertWholeDecks(table.state)
        table.end()
        assertEquals(1, table.view(0).active!!.defenders)
        table.attack(1)
        assertEquals(listOf(40, 20), table.damage())
        assertEquals(0, table.view(0).active!!.defenders)
        assertEquals(listOf("80"), table.numbers(table.side(0).discard))
        table.end().attack(1)
        assertEquals("KnockOut", table.state.events.first { it.kind == Happening.KnockOut }.kind.name)
    }

    @Test fun twoDefendersTakeFortyOffAndTheyStayThroughEvolvingAndBenching() {
        val table = table(9) { a, b -> listOf(a.side(a.pokemon(1, "50", "101"), a.pokemon(3, "31"), hand = "80 29"), b.side(b.pokemon(2, "52", "97"))) }
        table.play(0, "80", 1)
        table.play(0, "29", 1)
        assertEquals(1, table.active(0).defenders.size)
        table.choose(0, "retreat:3:Psychic")
        assertEquals(1, table.view(0).bench.single().defenders)
        assertEquals(20, reduced(60, 2))
        assertEquals(0, reduced(10, 2))
        table.end().end()
        assertEquals(0, table.view(0).bench.single().defenders)
        assertWholeDecks(table.state)
    }

    @Test fun defenderDoesNotStopPoison() {
        val table = table(9) { a, b -> listOf(a.side(a.pokemon(1, "31").copy(poisoned = true), hand = "80"), b.side(b.pokemon(2, "52"))) }
        table.play(0, "80", 1)
        assertEquals(10, table.end().active(0).damage)
    }

    @Test fun aKnockedOutPokemonTakesItsDefenderToTheDiscardPile() {
        val table = table(9) { a, b -> listOf(a.side(a.pokemon(1, "43"), a.pokemon(3, "31"), hand = "80", discard = ""), b.side(b.pokemon(2, "52 34", "97 97 97"))) }
        table.play(0, "80", 1)
        table.end().attack(0)
        assertEquals(listOf("80", "43"), table.numbers(table.side(0).discard))
        assertWholeDecks(table.state)
    }

    // Sand-attack

    private fun sanded(near: String, energy: String, vararg flips: Boolean, hand: String = "", edit: InPlay.() -> InPlay = { this }) =
        table(10, *flips) { a, b -> listOf(a.side(a.pokemon(1, near, energy).edit(), a.pokemon(3, "31", "101"), hand = hand), b.side(b.pokemon(2, "62", "97"))) }.attack(0)

    @Test fun sandAttackMakesTheNextAttackNeedHeads() {
        val tails = sanded("43", "101", false)
        assertEquals(listOf("Sand-attack"), tails.view(0).active!!.effects)
        tails.attack(0)
        assertEquals(listOf(Triple(0, "Sand-attack", listOf(false))), tails.flips())
        assertEquals(listOf(10, 0), tails.damage())
        assertEquals(emptyList<String>(), tails.view(0).active!!.effects)
        val heads = sanded("43", "101", true, true).attack(0)
        assertEquals(10, heads.active(1).damage)
        assertEquals(Condition.Paralyzed, heads.active(1).condition)
    }

    @Test fun sandAttackLastsOneTurnAndEndsWithTheBenchOrEvolving() {
        assertEquals(10, sanded("43", "101", false).end().end().attack(0).active(1).damage)
        val switched = sanded("58", "100", true, true, hand = "95")
        switched.play(0, "95", 3)
        assertEquals(20, switched.attack(0).active(1).damage)
        assertEquals(listOf("Doubleslap"), switched.flips().map { it.second })
        val evolved = sanded("43", "101 101 101", hand = "32")
        evolved.play(0, "32", 1)
        assertEquals("Super Psy", evolved.attack(1).happened(Happening.Attack).last().text)
        assertEquals(emptyList<Any>(), evolved.flips())
    }

    @Test fun anAttackStoppedBySandStillPaysAndSkipsTheConfusionFlip() {
        val table = sanded("10", "101 101", false, edit = ::confused).attack(1)
        assertEquals(listOf("Sand-attack"), table.flips().map { it.second })
        assertEquals(listOf(10, 0), table.damage())
        assertEquals(listOf("101"), table.numbers(table.active(0).energy))
        assertEquals(emptyList<String>(), table.view(0).active!!.effects)
    }

    // Destiny Bond

    private fun bonded(far: String, energy: String, vararg flips: Boolean, poisoned: Boolean = false, bench: Boolean = true, hand: String = "",
                       prizes: List<Int> = listOf(6, 6)) = table(9, *flips) { a, b -> listOf(
        a.side(a.pokemon(1, "50", "101 101").copy(poisoned = poisoned), *if (bench) arrayOf(a.pokemon(3, "31")) else emptyArray(), prizes = prizes[0], discard = ""),
        b.side(b.pokemon(2, far, energy), *if (bench) arrayOf(b.pokemon(4, "63")) else emptyArray(), hand = hand, prizes = prizes[1]))
    }.attack(1)

    @Test fun destinyBondTakesTheAttackerToo() {
        val table = bonded("52 34", "97 97 97 97").attack(1)
        assertEquals(listOf(null, null), table.state.sides.map { it.active })
        assertEquals(1, table.happened(Happening.Bond).size)
        assertEquals(listOf("101", "101", "50"), table.numbers(table.side(0).discard))
        for ((player, kind, pick) in listOf(Triple(0, Kind.Prize, "prize:0"), Triple(0, Kind.Replace, "pokemon:3"), Triple(1, Kind.Prize, "prize:0"), Triple(1, Kind.Replace, "pokemon:4"))) {
            assertEquals(listOf(player to kind), table.kinds())
            table.choose(player, pick)
        }
        assertEquals(listOf(5, 5), table.state.sides.map { side -> side.prizes.count { it != null } })
        assertWholeDecks(table.state)
    }

    @Test fun destinyBondDoesNothingIfGastlySurvivesOrFallsToPoison() {
        val resisted = bonded("52", "97").attack(0)
        assertEquals(listOf(0, 0), resisted.damage())
        assertNotNull(resisted.active(1))
        val poison = table(9) { a, b -> listOf(a.side(a.pokemon(1, "50", "101 101", damage = 10).copy(poisoned = true), a.pokemon(3, "31")), b.side(b.pokemon(2, "52"))) }
        poison.attack(1).end()
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), poison.kinds().toSet())
        assertEquals(2, poison.active(1).id)
    }

    @Test fun destinyBondLastsOneTurnAndEndsOnTheBench() {
        val late = bonded("63 42", "102 102 102").end().end().attack(1)
        assertEquals(2, late.active(1).id)
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), late.kinds().toSet())
        val gust = bonded("63 42", "102 102 102", hand = "93")
        gust.play(1, "93", 3)
        assertEquals(emptyList<String>(), gust.view(0).bench.single().effects)
    }

    @Test fun destinyBondCanWinOrStartSuddenDeath() {
        assertEquals(Result(0, listOf(Reason.Prizes)), bonded("63 42", "102 102 102", prizes = listOf(1, 6)).attack(1).state.result)
        val chance = Script(tops = listOf("50 101 101 101 101 101 101", "52 97 97 97 97 97 97"), dealt = decks.flatMap(BOOK::deck))
        val last = Table(10, 1, chance, decks) { a, b -> listOf(a.side(a.pokemon(1, "50").copy(effects = mapOf(Lasting.DestinyBond to 10))),
            b.side(b.pokemon(2, "63 42", "102 102 102"))) }.attack(1)
        assertEquals(1, last.happened(Happening.SuddenDeath).size)
        assertEquals(setOf(0 to Kind.Active, 1 to Kind.Active), last.kinds().toSet())
    }

    // Leek Slap

    private fun farfetchd(vararg flips: Boolean, hand: String = "", edit: InPlay.() -> InPlay = { this }) = table(10, *flips) { a, b ->
        listOf(a.side(a.pokemon(1, "31"), a.pokemon(3, "31")), b.side(b.pokemon(2, "27", "97 97 97").edit(), b.pokemon(4, "63"), hand = hand))
    }

    @Test fun leekSlapWorksOncePerStayInPlayAlsoOnTails() {
        for (heads in listOf(true, false)) {
            val table = farfetchd(heads).attack(0)
            assertEquals(if (heads) 30 else 0, table.active(0).damage)
            table.end()
            assertEquals(listOf("attack:1", "retreat:4:Fighting"), table.moves())
            table.choose(1, "retreat:4:Fighting")
            table.end().end()
            val farfetchd = table.side(1).bench.single()
            assertTrue(farfetchd.usedUp)
        }
    }

    @Test fun leekSlapIsUsedUpBySandAttackButNotByConfusion() {
        val sand = farfetchd(false, edit = { copy(effects = mapOf(Lasting.SandAttack to 10)) }).attack(0)
        assertTrue(sand.active(1).usedUp)
        val confused = farfetchd(false, edit = ::confused).attack(0)
        assertFalse(confused.active(1).usedUp)
        assertEquals(20, confused.active(1).damage)
        assertTrue("attack:0" in confused.end().moves())
    }

    // Selfdestruct

    private fun magnemite(near: Int = 6, far: Int = 6, active: Int = 0, hand: String = "", own: List<Int> = listOf(0, 0), other: List<Int> = listOf(0, 0)) =
        table(9) { a, b -> listOf(
            a.side(a.pokemon(1, "53", "100 100"), a.pokemon(3, "58", damage = own[0]), a.pokemon(4, "43", damage = own[1]), hand = hand, prizes = near, discard = ""),
            b.side(b.pokemon(2, "52 34", damage = active), b.pokemon(5, "63", damage = other[0]), b.pokemon(6, "62", damage = other[1]), prizes = far))
        }

    @Test fun selfdestructHurtsBothBenchesWithoutWeaknessOrResistance() {
        val table = magnemite().attack(1)
        assertEquals(listOf(Triple(2, 40, "attack"), Triple(5, 10, "attack"), Triple(6, 10, "attack"), Triple(3, 10, "attack"), Triple(4, 10, "attack"),
            Triple(1, 40, "self")), table.hits())
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), table.kinds().toSet())
    }

    @Test fun defendersReduceSelfdestructOnTheirPokemonOnly() {
        val table = magnemite(hand = "80")
        table.play(0, "80", 1)
        assertEquals(20, table.attack(1).active(0).damage)
        assertEquals(listOf(10, 10), table.side(0).bench.map { it.damage })
        val benched = magnemite(hand = "80")
        benched.play(0, "80", 3)
        assertEquals(listOf(0, 10), benched.attack(1).side(0).bench.map { it.damage })
    }

    @Test fun everyPokemonKnockedOutOnABenchIsWorthAPrize() {
        val table = magnemite(own = listOf(30, 0), other = listOf(30, 30)).attack(1)
        assertEquals(listOf(4), table.side(0).bench.map { it.id })
        assertEquals(emptyList<Int>(), table.side(1).bench.map { it.id })
        assertEquals(2, table.active(1).id)
        for ((player, kind, pick) in listOf(Triple(1, Kind.Prize, "prize:0"), Triple(1, Kind.Prize, "prize:1"),
            Triple(0, Kind.Prize, "prize:5"), Triple(0, Kind.Prize, "prize:0"), Triple(0, Kind.Replace, "pokemon:4"))) {
            assertEquals(listOf(player to kind), table.kinds())
            table.choose(player, pick)
        }
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertEquals(listOf(4, 4), table.state.sides.map { side -> side.prizes.count { it != null } })
        assertWholeDecks(table.state)
    }

    @Test fun oneSideLosingSeveralAnswersTogetherAndTakesThePrizesInTurn() {
        val table = magnemite(own = listOf(30, 0)).attack(1)
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), table.kinds().toSet())
        table.choose(1, "prize:0")
        table.choose(0, "pokemon:4")
        assertEquals(listOf(1 to Kind.Prize), table.kinds())
        table.choose(1, "prize:1")
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
    }

    @Test fun selfdestructCanWinWithSeveralPrizesAtOnce() {
        val far = magnemite(far = 2, own = listOf(30, 0)).attack(1)
        assertEquals(Result(1, listOf(Reason.Prizes)), far.state.result)
        assertEquals(List(6) { null }, far.side(1).prizes)
        val more = magnemite(near = 2, own = listOf(0, 0), active = 40, other = listOf(30, 30)).attack(1)
        assertEquals(Result(0, listOf(Reason.Prizes, Reason.NoPokemon)), more.state.result)
        assertWholeDecks(more.state)
    }

    // Trainers

    private fun trainer(hand: String, vararg flips: Boolean, deck: Int = 20, tops: List<String> = emptyList()) = table(9, *flips, tops = tops) { a, b ->
        listOf(a.side(a.pokemon(1, "58"), hand = hand, deck = deck), b.side(b.pokemon(2, "52")))
    }
    private fun Table.offered(number: String) = state.asks.single().options.filterIsInstance<Play>().filter { it.card == inHand(state.player, number) }

    @Test fun computerSearchCostsTwoCardsAndFindsAnyCard() {
        val table = trainer("71 101 94 58", tops = listOf("43"))
        val sizes = table.side(0).let { it.deck.size to it.discard.size }
        table.play(0, "71")
        val cost = table.state.asks.single()
        assertEquals(listOf(Kind.Discard, 2, 2, 3), listOf(cost.kind, cost.min, cost.max, cost.options.size))
        val (energy, potion, pikachu) = table.side(0).hand
        assertFalse(table.game.answer(cost.id, 0, listOf("card:$energy")))
        assertFalse(table.game.answer(cost.id, 0, listOf("card:$energy", "card:$potion", "card:$pikachu")))
        table.choose(0, "card:$energy", "card:$potion")
        assertEquals(listOf("101", "94"), table.happened(Happening.Toss).single().cards)
        val search = table.state.asks.single()
        assertEquals(listOf(Kind.Search, 1, 1), listOf(search.kind, search.min, search.max))
        assertEquals(table.side(0).deck.sorted().map { "card:$it" }, table.keys(0))
        assertFalse(table.game.answer(search.id, 0, emptyList()))
        val wanted = table.side(0).deck.last()
        table.choose(0, "card:$wanted")
        assertEquals(listOf(pikachu, wanted), table.side(0).hand)
        assertEquals(sizes.first - 1 to sizes.second + 3, table.side(0).let { it.deck.size to it.discard.size })
        assertEquals("43", table.numbers(table.side(0).deck).first())
        assertEquals(Event(0, Happening.Search, 0), table.state.events.last().copy(n = 0))
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun onlyTheSearchingPhoneSeesTheDeck() {
        val table = trainer("71 101 94", tops = listOf(""))
        table.play(0, "71")
        table.choose(0, *table.keys(0).toTypedArray())
        val board = boardView(emptyList(), table.game, null).asks.single()
        assertEquals(Kind.Search to emptyList<OptionView>(), board.kind to board.options)
        val other = phoneView(1, emptyList(), table.game, null)
        assertEquals(null to Kind.Search, other.ask to other.waiting)
        assertEquals(20, phoneView(0, emptyList(), table.game, null).ask!!.options.size)
    }

    @Test fun computerSearchNeedsTwoOtherCardsAndMayFindAnEmptyDeck() {
        assertEquals(emptyList<Play>(), trainer("71 101").offered("71"))
        assertEquals(listOf(true), trainer("71 101 94").offered("71").map { it.effect })
        val empty = trainer("71 101 94", deck = 0)
        assertEquals(listOf(false), empty.offered("71").map { it.effect })
        empty.play(0, "71")
        empty.choose(0, *empty.keys(0).toTypedArray())
        assertEquals(emptyList<Int>(), empty.side(0).hand)
        assertEquals(listOf(0 to Kind.Menu), empty.kinds())
    }

    @Test fun professorOakReplacesTheHandWithSevenCards() {
        val table = trainer("88 101 94")
        val next = table.side(0).deck.take(7)
        table.play(0, "88")
        assertEquals(next, table.side(0).hand)
        assertEquals(listOf("88", "101", "94"), table.numbers(table.side(0).discard).takeLast(3))
        assertEquals(7, table.happened(Happening.Draw).single().amount)
        assertWholeDecks(table.state)
    }

    @Test fun professorOakDrawsWhatIsLeftAndMayBeTheOnlyCard() {
        val few = trainer("88 101", deck = 3)
        few.play(0, "88")
        assertEquals(3, few.side(0).hand.size)
        assertNull(few.state.result)
        val alone = trainer("88")
        alone.play(0, "88")
        assertEquals(7, alone.side(0).hand.size)
        assertEquals(emptyList<Event>(), alone.happened(Happening.Toss))
        assertEquals(listOf(false), trainer("88", deck = 0).offered("88").map { it.effect })
    }

    private fun removal(own: String, ownBench: String, vararg other: String) = table(10) { a, b -> listOf(
        a.side(a.pokemon(1, "31", other[0]), *other.drop(1).mapIndexed { i, energy -> a.pokemon(3 + i, "58", energy) }.toTypedArray(), discard = ""),
        b.side(b.pokemon(2, "52", own), b.pokemon(9, "63", ownBench), hand = "79", discard = ""))
    }

    @Test fun superEnergyRemovalPaysOneAndTakesUpToTwoFromOnePokemon() {
        val table = removal("97", "102 97", "101 101 100", "100")
        assertEquals(listOf("2", "9"), table.plays(1, "79"))
        table.play(1, "79", 9)
        assertEquals(listOf("energy:9:Water", "energy:9:Fighting"), table.keys(1))
        table.choose(1, "energy:9:Water")
        assertEquals(listOf("79", "102"), table.numbers(table.side(1).discard))
        assertEquals(listOf(1 to Kind.Target), table.kinds())
        assertEquals(listOf("pokemon:1", "pokemon:3"), table.keys(1))
        table.choose(1, "pokemon:1")
        assertEquals(listOf("energies:1", "energies:1:Lightning", "energies:1:Psychic", "energies:1:Lightning,Psychic", "energies:1:Psychic,Psychic"), table.keys(1))
        assertEquals(table.keys(1), boardView(emptyList(), table.game, null).asks.single().options.map { it.key })
        table.choose(1, "energies:1:Lightning,Psychic")
        assertEquals(listOf("101"), table.numbers(table.active(0).energy))
        assertEquals(setOf("100", "101"), table.numbers(table.side(0).discard).toSet())
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun superEnergyRemovalMayTakeOneOrNothingAfterPaying() {
        val table = removal("97", "", "101")
        table.play(1, "79", 2)
        assertEquals(listOf(1 to Kind.Strip), table.kinds())
        assertEquals(listOf("energies:1", "energies:1:Psychic"), table.keys(1))
        table.choose(1, "energies:1")
        assertEquals(1, table.active(0).energy.size)
        assertEquals(emptyList<Int>(), table.active(1).energy)
    }

    @Test fun superEnergyRemovalNeedsAnEnergyToPayButNoTarget() {
        assertEquals(emptyList<String>(), removal("", "", "101").plays(1, "79"))
        val table = removal("97", "", "")
        assertEquals(listOf(false), table.offered("79").map { it.effect })
        table.play(1, "79", 2)
        assertEquals(listOf("79", "97"), table.numbers(table.side(1).discard))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
    }

    @Test fun everyPairingStartsWithSixtyCardsEach() {
        for (seed in 0 until 16L) {
            val pair = pairing(seed)
            val game = Game(pair.map(BOOK::deck), Dice(seed))
            assertWholeDecks(game.state)
            assertEquals(pair, game.cards.chunked(60).map { deck -> DECKS.single { BOOK.deck(it) == deck } })
        }
    }
}
