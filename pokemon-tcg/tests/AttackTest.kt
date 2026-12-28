package pokemon

import org.junit.Assert.*
import org.junit.Test

class AttackTest {
    /** What the attack or retreat did, up to the start of the next turn. */
    private fun Table.told() = state.events.takeWhile { it.kind != Happening.Turn }.map { event ->
        listOfNotNull(event.kind.name, event.player, event.pokemon, event.card, event.amount,
            event.coins.takeIf { it.isNotEmpty() }, event.text.takeIf { it.isNotEmpty() }).joinToString(" ")
    }

    private fun Table.damage() = listOf(active(0).damage, active(1).damage)

    /** Overgrowth's Active 1 attacks Brushfire's Active 2. */
    private fun overgrowth(stack: String, energy: String, against: String, vararg flips: Boolean, attack: Int, damage: Int = 0,
                           edit: InPlay.() -> InPlay = { this }, other: InPlay.() -> InPlay = { this }) =
        Table(9, 0, Script(*flips)) { a, b -> listOf(
            a.side(a.pokemon(1, stack, energy, damage).edit()), b.side(b.pokemon(2, against).other()))
        }.also { it.choose(0, "attack:$attack") }

    /** Brushfire's Active 2 attacks Overgrowth's Active 1. */
    private fun brushfire(stack: String, energy: String, against: String, vararg flips: Boolean, attack: Int, damage: Int = 0,
                          edit: InPlay.() -> InPlay = { this }, other: InPlay.() -> InPlay = { this }) =
        Table(10, 1, Script(*flips)) { a, b -> listOf(
            a.side(a.pokemon(1, against).other()), b.side(b.pokemon(2, stack, energy, damage).edit()))
        }.also { it.choose(1, "attack:$attack") }

    private fun confused(pokemon: InPlay) = pokemon.copy(condition = Condition.Confused)

    @Test fun bubblebeamParalyzesOnHeads() {
        val heads = overgrowth("35 6", "102 102 102 102", "66", true, attack = 1)
        assertEquals(listOf("Attack 0 1 Bubblebeam", "Damage 1 2 40 attack", "Coins 0 [true] Bubblebeam", "Inflict 1 2 Paralyzed"), heads.told())
        assertEquals(Condition.Paralyzed, heads.active(1).condition)
        val tails = overgrowth("35 6", "102 102 102 102", "66", false, attack = 1)
        assertEquals(listOf("Attack 0 1 Bubblebeam", "Damage 1 2 40 attack", "Coins 0 [false] Bubblebeam"), tails.told())
        assertNull(tails.active(1).condition)
    }

    @Test fun twineedleDoesThirtyForEachHeads() {
        for ((flips, damage) in listOf(listOf(true, true) to 60, listOf(false, true) to 30, listOf(false, false) to 0)) {
            val table = overgrowth("69 33 17", "99 99 99", "68 12", *flips.toBooleanArray(), attack = 0)
            assertEquals(damage, table.active(1).damage)
            assertEquals("Coins 0 $flips Twineedle", table.told()[1])
        }
    }

    @Test fun poisonStingPoisonsOnHeads() {
        val beedrill = overgrowth("69 33 17", "99 99 99", "28", true, attack = 1)
        assertEquals(listOf("Attack 0 1 Poison Sting", "Damage 1 2 40 attack", "Coins 0 [true] Poison Sting",
            "Inflict 1 2 Poisoned", "Damage 1 2 10 poison"), beedrill.told())
        assertTrue(beedrill.active(1).poisoned)
        val tails = overgrowth("69 33 17", "99 99 99", "28", false, attack = 1)
        assertEquals(40, tails.active(1).damage)
        assertFalse(tails.active(1).poisoned)

        val weedle = brushfire("69", "99", "44", true, attack = 0)
        assertEquals(20, weedle.active(0).damage)
        assertTrue(weedle.active(0).poisoned)
        assertEquals(10, brushfire("69", "99", "44", false, attack = 0).active(0).damage)
    }

    @Test fun poisonpowderHurtsAfterEachPlayersTurn() {
        val table = overgrowth("44 30", "99 99 99", "28", attack = 1)
        assertEquals(listOf("Attack 0 1 Poisonpowder", "Damage 1 2 20 attack", "Inflict 1 2 Poisoned", "Damage 1 2 10 poison"), table.told())
        assertEquals(30, table.active(1).damage)
        table.choose(1, "end")
        assertEquals(40, table.active(1).damage)
        assertEquals(0, table.active(0).damage)
    }

    @Test fun kakunasPoisonpowderNeedsHeads() {
        assertEquals(30, overgrowth("69 33", "99 99", "28", true, attack = 1).active(1).damage)
        assertEquals(20, overgrowth("69 33", "99 99", "28", false, attack = 1).active(1).damage)
    }

    @Test fun aSecondPoisonDoesNotStack() {
        val table = overgrowth("44 30", "99 99 99", "28", attack = 1, other = { copy(poisoned = true) })
        assertEquals(30, table.active(1).damage)
    }

    private fun stiffened(flip: Boolean, attacker: String, energy: String, vararg flips: Boolean) =
        Table(9, 0, Script(flip, *flips)) { a, b -> listOf(
            a.side(a.pokemon(1, "69 33", "102 102")), b.side(b.pokemon(2, attacker, energy)))
        }.also { it.choose(0, "attack:0") }

    @Test fun stiffenStopsTakeDownButNotItsRecoil() {
        val table = stiffened(true, "28 23", "98 98 98 98")
        assertEquals(listOf("Attack 0 1 Stiffen", "Coins 0 [true] Stiffen", "Shield 0 1"), table.told())
        assertTrue(boardView(emptyList(), table.game, null).table!!.sides[0].active!!.shielded)
        table.choose(1, "attack:1")
        assertEquals(listOf(0, 30), table.damage())
        assertFalse(boardView(emptyList(), table.game, null).table!!.sides[0].active!!.shielded)
    }

    @Test fun stiffenDoesNotStopPoison() {
        val table = stiffened(true, "66", "99 99 99")
        table.choose(1, "attack:1")
        assertTrue(table.active(0).poisoned)
        assertEquals(10, table.active(0).damage)
        assertEquals(listOf("poison"), table.state.events.filter { it.kind == Happening.Damage }.map { it.text })
    }

    @Test fun stiffenNeedsHeadsAndLastsOneTurn() {
        val tails = stiffened(false, "46", "98 98")
        tails.choose(1, "attack:0")
        assertEquals(20, tails.active(0).damage)

        val heads = stiffened(true, "46", "98 98")
        heads.choose(1, "attack:0")
        assertEquals(0, heads.active(0).damage)
        heads.choose(0, "end")
        heads.choose(1, "attack:0")
        assertEquals(20, heads.active(0).damage)
    }

    @Test fun flailCountsMagikarpsCounters() {
        val table = overgrowth("35", "102", "28", attack = 1, damage = 20)
        assertEquals(40, table.active(1).damage)
        assertEquals(20, boardView(emptyList(), table.game, null).table!!.sides[1].active!!.left)
        assertEquals(0, overgrowth("35", "102", "28", attack = 1).active(1).damage)
    }

    @Test fun leechSeedRemovesOneCounterUnlessItsDamageIsPrevented() {
        val table = overgrowth("44", "99 99", "46", attack = 0, damage = 30)
        assertEquals(listOf(20, 20), table.damage())
        assertEquals(listOf("Attack 0 1 Leech Seed", "Damage 1 2 20 attack", "Heal 0 1 10"), table.told())
        assertEquals(listOf(0, 20), overgrowth("44", "99 99", "46", attack = 0).damage())
        assertEquals(listOf(30, 0), overgrowth("44", "99 99", "46", attack = 0, damage = 30, other = { copy(shieldUntil = 9) }).damage())
    }

    @Test fun recoverPaysOneWaterAndRemovesAllDamage() {
        val table = overgrowth("65 64", "102 102 99", "46", attack = 0, damage = 40)
        assertEquals(listOf(0, 0), table.damage())
        assertEquals(listOf("102", "99"), numbers(table.active(0).energy))
        assertEquals("102", numbers(table.side(0).discard).last())
        assertEquals(listOf("Attack 0 1 Recover", "Discard 0 1 102", "Heal 0 1 40"), table.told())
        assertWholeDecks(table.state)
    }

    @Test fun starFreezeHoldsArcanineForItsNextTurn() {
        val table = Table(9, 0, Script(true)) { a, b -> listOf(
            a.side(a.pokemon(1, "65 64", "102 102 102")),
            b.side(b.pokemon(2, "28 23", "98 98 98 98"), b.pokemon(3, "46")))
        }
        table.choose(0, "attack:1")
        assertEquals(40, table.active(1).damage)
        assertEquals(Condition.Paralyzed, table.active(1).condition)
        assertEquals(listOf("end"), table.keys(1).filter { !it.startsWith("play") })
        table.choose(1, "end")
        assertNull(table.active(1).condition)
        table.choose(0, "end")
        assertEquals(listOf("attack:0", "attack:1", "retreat:3:Fire,Fire,Fire", "end"), table.keys(1).filter { !it.startsWith("play") })
        assertEquals(40, table.active(1).damage)
    }

    @Test fun starFreezeOnTailsOnlyDamages() {
        val table = overgrowth("65 64", "102 102 102", "28 23", false, attack = 1)
        assertEquals(40, table.active(1).damage)
        assertNull(table.active(1).condition)
    }

    @Test fun lureBringsUpTheChosenBenchedPokemon() {
        val table = Table(10, 1) { a, b -> listOf(
            a.side(a.pokemon(1, "44", damage = 10).copy(poisoned = true, condition = Condition.Confused), a.pokemon(3, "65"), a.pokemon(4, "35")),
            b.side(b.pokemon(2, "68 12", "99 99")))
        }
        table.choose(1, "attack:0")
        assertEquals(listOf(1 to Kind.Lure), table.kinds())
        assertEquals(listOf("pokemon:3", "pokemon:4"), table.keys(1))
        assertEquals(1, table.active(0).id)
        table.choose(1, "pokemon:4")
        assertEquals(listOf("Attack 1 2 Lure", "Active 0 4 35"), table.told())
        assertEquals(listOf(0, 0), table.damage())
        assertEquals(listOf(3, 1), table.side(0).bench.map { it.id })
        val lured = table.side(0).bench[1]
        assertEquals(listOf<Any?>(10, false, null), listOf(lured.damage, lured.poisoned, lured.condition))
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
    }

    @Test fun lureWithoutABenchDoesNothing() {
        val table = brushfire("68 12", "99 99", "44", attack = 0)
        assertEquals(listOf("Attack 1 2 Lure"), table.told())
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
    }

    @Test fun aConfusedLureChoosesFirstAndFailsOnTails() {
        for ((flip, active) in listOf(false to 1, true to 3)) {
            val table = Table(10, 1, Script(flip)) { a, b -> listOf(
                a.side(a.pokemon(1, "44"), a.pokemon(3, "65")), b.side(confused(b.pokemon(2, "68 12", "99 99"))))
            }
            table.choose(1, "attack:0")
            assertEquals(listOf(1 to Kind.Lure), table.kinds())
            table.choose(1, "pokemon:3")
            assertEquals(active, table.active(0).id)
            assertEquals(if (flip) 0 else 20, table.active(1).damage)
        }
    }

    @Test fun fireAttacksDiscardOneFireEnergy() {
        val blast = brushfire("68 12", "98 98 98 98", "69 33 17", attack = 1)
        assertEquals(160, blast.state.events.single { it.kind == Happening.Damage }.amount)
        assertEquals(listOf("98", "98", "98"), numbers(blast.active(1).energy))
        assertEquals("98", numbers(blast.side(1).discard).last())
        assertWholeDecks(blast.state)

        for ((stack, energy, attack, damage) in listOf(
            listOf("28 23", "99 98 98", "0", 50), listOf("46 24", "99 98 98", "1", 50), listOf("46", "99 98", "1", 30))) {
            val table = brushfire(stack as String, energy as String, "35 6", attack = (attack as String).toInt())
            assertEquals(stack, damage, table.active(0).damage)
            assertEquals(stack, energy.split(" ").dropLast(1), numbers(table.active(1).energy))
        }
    }

    @Test fun takeDownHurtsArcanineToo() {
        val table = brushfire("28 23", "98 98 98 98", "44 30", attack = 1)
        assertEquals(listOf("Attack 1 2 Take Down", "Damage 0 1 160 attack", "Damage 1 2 30 self", "KnockOut 0 1 30", "Win 1"), table.told())
    }

    private fun bothFall(near: Int = 6, far: Int = 6, bench: Boolean = false, chance: Chance = Script()) = Table(10, 1, chance) { a, b ->
        listOf(
            a.side(a.pokemon(1, "44 30"), *if (bench) arrayOf(a.pokemon(3, "65")) else emptyArray(), prizes = near),
            b.side(b.pokemon(2, "28 23", "98 98 98 98", damage = 70),
                *if (bench) arrayOf(b.pokemon(4, "46")) else emptyArray(), prizes = far))
    }.also { it.choose(1, "attack:1") }

    @Test fun takeDownKnocksOutBothAndTheNextPlayerChoosesFirst() {
        val table = bothFall(bench = true)
        assertEquals(listOf(null, null), table.state.sides.map { it.active })
        for ((ask, pick) in listOf((0 to Kind.Prize) to "prize:0", (0 to Kind.Replace) to "pokemon:3",
            (1 to Kind.Prize) to "prize:5", (1 to Kind.Replace) to "pokemon:4")) {
            assertEquals(listOf(ask), table.kinds())
            table.choose(ask.first, pick)
        }
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertEquals(listOf(5, 5), table.state.sides.map { side -> side.prizes.count { it != null } })
        assertWholeDecks(table.state)
    }

    @Test fun lastPokemonFallingTogetherStartsSuddenDeath() {
        val chance = Script(true, tops = listOf("65 102 99 99 99 99 99", "46 98 98 98 98 98 98"))
        val table = bothFall(chance = chance)
        assertNull(table.state.result)
        assertEquals(Happening.SuddenDeath, table.state.events.last().kind)
        for (player in 0..1) {
            table.choose(player, table.keys(player).single())
            table.choose(player)
        }
        assertEquals(listOf(1, 1), table.state.sides.map { it.prizes.size })
        chance.assertUsedUp()
    }

    @Test fun lastPrizeAndLastPokemonBeatOneWin() {
        assertEquals(Result(1, listOf(Reason.Prizes, Reason.NoPokemon)), bothFall(near = 4, far = 1).state.result)
        assertEquals(Result(0, listOf(Reason.Prizes, Reason.NoPokemon)), bothFall(near = 1, far = 4).state.result)
    }

    @Test fun hornHazardDoesNothingOnTails() {
        val heads = brushfire("55", "99", "35 6", true, attack = 0)
        assertEquals(listOf("Attack 1 2 Horn Hazard", "Coins 1 [true] Horn Hazard", "Damage 0 1 60 attack"), heads.told())
        val tails = brushfire("55", "99", "35 6", false, attack = 0)
        assertEquals(listOf("Attack 1 2 Horn Hazard", "Coins 1 [false] Horn Hazard"), tails.told())
        assertEquals(0, tails.active(0).damage)
    }

    @Test fun tangelaBindsOnHeadsAndAlwaysPoisons() {
        val bind = brushfire("66", "99 98", "35 6", true, attack = 0)
        assertEquals(40, bind.active(0).damage)
        assertEquals(Condition.Paralyzed, bind.active(0).condition)
        assertNull(brushfire("66", "99 98", "35 6", false, attack = 0).active(0).condition)
        val powder = brushfire("66", "99 99 99", "65 64", attack = 1)
        assertTrue(powder.active(0).poisoned)
        assertEquals(30, powder.active(0).damage)
    }

    @Test fun confuseRayConfusesOnHeads() {
        val heads = brushfire("68", "98 98", "65", true, attack = 0)
        assertEquals(listOf("Attack 1 2 Confuse Ray", "Damage 0 1 10 attack", "Coins 1 [true] Confuse Ray", "Inflict 0 1 Confused"), heads.told())
        assertEquals(Condition.Confused, heads.active(0).condition)
        val tails = brushfire("68", "98 98", "65", false, attack = 0)
        assertEquals(10, tails.active(0).damage)
        assertNull(tails.active(0).condition)
    }

    @Test fun theNewestConditionReplacesTheOldOneButNotPoison() {
        val table = brushfire("68", "98 98", "65", true, attack = 0, other = { copy(condition = Condition.Paralyzed, poisoned = true) })
        assertEquals(Condition.Confused, table.active(0).condition)
        assertTrue(table.active(0).poisoned)
        val bound = brushfire("66", "99 98", "65", true, attack = 0, other = ::confused)
        assertEquals(Condition.Paralyzed, bound.active(0).condition)
    }

    @Test fun aConfusedAttackerHurtsItselfOnTails() {
        val tails = overgrowth("44 30", "99 99 99", "28", false, attack = 1, edit = ::confused)
        assertEquals(listOf("Attack 0 1 Poisonpowder", "Coins 0 [false] Confused", "Damage 0 1 20 self"), tails.told())
        assertEquals(listOf(20, 0), tails.damage())
        assertFalse(tails.active(1).poisoned)
        assertEquals(Condition.Confused, tails.active(0).condition)
        val heads = overgrowth("44 30", "99 99 99", "28", true, attack = 1, edit = ::confused)
        assertEquals(listOf(0, 30), heads.damage())
    }

    @Test fun aConfusedAttackerStillPaysItsEnergy() {
        val table = brushfire("46", "98 98", "44", false, attack = 1, edit = ::confused)
        assertEquals(listOf(0, 20), table.damage())
        assertEquals(listOf("98"), numbers(table.active(1).energy))
    }

    @Test fun confusionCanKnockOutTheAttacker() {
        val table = Table(9, 0, Script(false)) { a, b -> listOf(
            a.side(confused(a.pokemon(1, "65", "102", damage = 20)), a.pokemon(3, "44")), b.side(b.pokemon(2, "46")))
        }
        table.choose(0, "attack:0")
        assertEquals(setOf(1 to Kind.Prize, 0 to Kind.Replace), table.kinds().toSet())
    }

    private fun confusedGyarados(flip: Boolean) = Table(9, 0, Script(flip)) { a, b -> listOf(
        a.side(confused(a.pokemon(1, "35 6", "102 102 102 102 102 102")), a.pokemon(3, "44")), b.side(b.pokemon(2, "46")))
    }.also { it.choose(0, "retreat:3:Water,Water,Water") }

    @Test fun aConfusedRetreatOnTailsCostsTheEnergyAndTheTry() {
        val table = confusedGyarados(false)
        assertEquals(1, table.active(0).id)
        assertEquals(3, table.active(0).energy.size)
        assertEquals(listOf("102", "102", "102"), numbers(table.side(0).discard).takeLast(3))
        assertEquals(Condition.Confused, table.active(0).condition)
        assertEquals("Coins 0 [false] Confused", table.told().last())
        assertEquals(listOf("attack:0", "end"), table.keys(0).filter { !it.startsWith("play") })
        assertWholeDecks(table.state)
        table.choose(0, "end")
        table.choose(1, "end")
        assertTrue("retreat:3:Water,Water,Water" in table.keys(0))
    }

    @Test fun evolvingAfterAFailedRetreatAllowsAnotherTry() {
        val table = Table(9, 0, Script(false)) { a, b -> listOf(
            a.side(confused(a.pokemon(1, "65", "102 102 102")), a.pokemon(3, "44"), hand = "64"), b.side(b.pokemon(2, "46")))
        }
        table.choose(0, "retreat:3:Water")
        assertTrue(table.keys(0).none { it.startsWith("retreat") })
        table.play(0, "64", 1)
        table.choose(0, "retreat:3:Water")
        assertEquals(3, table.active(0).id)
    }

    @Test fun aConfusedRetreatOnHeadsWorksAndCuresIt() {
        val table = confusedGyarados(true)
        assertEquals(3, table.active(0).id)
        assertEquals(listOf("Coins 0 [true] Confused", "Active 0 3 44"), table.told().takeLast(2))
        val gyarados = table.side(0).bench.single()
        assertEquals(3, gyarados.energy.size)
        assertNull(gyarados.condition)
    }

    @Test fun evolvingFreesAParalyzedPokemon() {
        val table = Table(9, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102").copy(condition = Condition.Paralyzed), a.pokemon(3, "44"), hand = "64"), b.side(b.pokemon(2, "46")))
        }
        assertFalse(table.keys(0).any { it.startsWith("retreat") || it.startsWith("attack") })
        table.play(0, "64", 1)
        assertTrue("retreat:3:Water" in table.keys(0))
    }

    @Test fun conditionsOnAKnockedOutPokemonDoNotReachTheNextActive() {
        val table = Table(9, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30", "99 99 99")), b.side(b.pokemon(2, "46", damage = 40), b.pokemon(3, "28")))
        }
        table.choose(0, "attack:1")
        table.choose(0, "prize:0")
        table.choose(1, "pokemon:3")
        assertFalse(table.active(1).poisoned)
        assertEquals(0, table.active(1).damage)
    }
}
