package pokemon

import org.junit.Assert.*
import org.junit.Test

class TrainersTest {
    private fun board(table: Table) = boardView(emptyList(), table.game, null)
    private fun phone(table: Table, player: Int) = phoneView(player, emptyList(), table.game, null)
    private fun left(table: Table, player: Int) = board(table).table!!.sides[player].active!!.left
    private fun offers(table: Table, player: Int, number: String) = table.state.asks.single().options.filterIsInstance<Play>()
        .filter { it.card == table.inHand(player, number) }.map { it.target to it.effect }
    private fun events(table: Table) = table.state.events.map { it.copy(n = 0) }
    private fun event(kind: Happening, player: Int, pokemon: Int? = null, card: String? = null, amount: Int? = null, text: String = "") =
        Event(0, kind, player, pokemon, card, amount, text = text)

    private fun assertPrivate(table: Table, chooser: Int, kind: Kind) {
        val ask = board(table).asks.single()
        assertEquals(kind, ask.kind)
        assertEquals(emptyList<OptionView>(), ask.options)
        assertEquals(emptyList<String>(), ask.shown)
        assertNull(phone(table, 1 - chooser).ask)
        assertEquals(kind, phone(table, 1 - chooser).waiting)
        assertEquals(table.keys(chooser), phone(table, chooser).ask!!.options.map { it.key })
    }

    private fun assertPublicEnergy(table: Table, chooser: Int, vararg keys: String) {
        assertEquals(listOf(chooser to Kind.Energy), table.kinds())
        assertEquals(keys.toList(), board(table).asks.single().options.map { it.key })
        assertEquals(keys.toList(), phone(table, chooser).ask!!.options.map { it.key })
        assertNull(phone(table, 1 - chooser).ask)
        assertEquals(Kind.Energy, phone(table, 1 - chooser).waiting)
    }

    @Test fun potionHealsTwentyOnAnyOwnPokemon() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "65", damage = 30)),
            b.side(b.pokemon(2, "28", "98", damage = 10), b.pokemon(3, "28 23", damage = 50), b.pokemon(4, "46"),
                hand = "94 94", discard = ""))
        }
        assertEquals(listOf(2 to true, 3 to true, 4 to false), offers(table, 1, "94"))
        table.play(1, "94", 3)
        assertEquals(30, table.side(1).bench[0].damage)
        table.play(1, "94", 2)
        assertEquals(0, table.active(1).damage)
        assertEquals(30, table.active(0).damage)
        assertEquals(listOf("94", "94"), numbers(table.side(1).discard))
        assertEquals(listOf("98"), numbers(table.active(1).energy))
        assertEquals(
            listOf(event(Happening.Trainer, 1, 3, "94"), event(Happening.Heal, 1, 3, amount = 20),
                event(Happening.Trainer, 1, 2, "94"), event(Happening.Heal, 1, 2, amount = 10)),
            events(table))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun potionOnAnUndamagedPokemonIsPlayedForNothing() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), hand = "94", discard = ""), b.side(b.pokemon(2, "46")))
        }
        assertEquals(listOf(1 to false), offers(table, 0, "94"))
        assertEquals(listOf(false), phone(table, 0).ask!!.options.filter { it.card == "94" }.map { it.effect })
        table.play(0, "94", 1)
        assertEquals(0, table.active(0).damage)
        assertEquals(emptyList<Int>(), table.side(0).hand)
        assertEquals(listOf("94"), numbers(table.side(0).discard))
        assertEquals(listOf(event(Happening.Trainer, 0, 1, "94")), events(table))
    }

    @Test fun superPotionCostsOneEnergyAndHealsForty() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30", "99 99", damage = 50), a.pokemon(3, "65", damage = 20), a.pokemon(4, "35", "102"),
                hand = "90", discard = ""),
            b.side(b.pokemon(2, "46", "98")))
        }
        assertEquals(listOf(1 to true, 4 to false), offers(table, 0, "90"))
        table.play(0, "90", 1)
        assertEquals(10, table.active(0).damage)
        assertEquals(listOf("99"), numbers(table.active(0).energy))
        assertEquals(listOf("90", "99"), numbers(table.side(0).discard))
        assertEquals(
            listOf(event(Happening.Trainer, 0, 1, "90"), event(Happening.Discard, 0, 1, "99"), event(Happening.Heal, 0, 1, amount = 40)),
            events(table))
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun superPotionAsksOnceWhichTypeToDiscardAndHealsAfterwards() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), a.pokemon(3, "44 30", "102 99 99", damage = 30), hand = "90", discard = ""),
            b.side(b.pokemon(2, "46")))
        }
        table.play(0, "90", 3)
        assertPublicEnergy(table, 0, "energy:3:Grass", "energy:3:Water")
        assertEquals(30, table.side(0).bench[0].damage)
        assertEquals(listOf("90"), numbers(table.side(0).discard))
        table.choose(0, "energy:3:Water")
        assertEquals(0, table.side(0).bench[0].damage)
        assertEquals(listOf("99", "99"), numbers(table.side(0).bench[0].energy))
        assertEquals(listOf("90", "102"), numbers(table.side(0).discard))
        assertEquals(event(Happening.Heal, 0, 3, amount = 30), events(table).last())
        assertEquals(listOf(0 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun superPotionIsNotOfferedWithoutEnergyOnYourSide() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "44", damage = 20), a.pokemon(3, "65", damage = 20), hand = "90 99"),
            b.side(b.pokemon(2, "46", "98 98")))
        }
        assertEquals(emptyList<String>(), table.plays(0, "90"))
        table.play(0, "99", 3)
        assertEquals(listOf("3"), table.plays(0, "90"))
    }

    @Test fun energyRemovalTakesOneEnergyFromAnyOpposingPokemon() {
        val table = Table(6, 1) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), a.pokemon(3, "65 64", "102 102"), a.pokemon(4, "44", "99"), discard = ""),
            b.side(b.pokemon(2, "46", "98"), hand = "92", discard = ""))
        }
        assertEquals(listOf(3 to true, 4 to true), offers(table, 1, "92"))
        table.play(1, "92", 3)
        assertEquals(listOf("102"), numbers(table.side(0).bench[0].energy))
        assertEquals(listOf("102"), numbers(table.side(0).discard))
        assertEquals(listOf("92"), numbers(table.side(1).discard))
        assertEquals(listOf(event(Happening.Trainer, 1, 3, "92"), event(Happening.Discard, 0, 3, "102")), events(table))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun energyRemovalLetsItsPlayerChooseTheType() {
        val table = Table(6, 1) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30", "102 99 102", damage = 40), discard = ""),
            b.side(b.pokemon(2, "46", "98"), hand = "92", discard = ""))
        }
        table.play(1, "92", 1)
        assertPublicEnergy(table, 1, "energy:1:Grass", "energy:1:Water")
        table.choose(1, "energy:1:Grass")
        assertEquals(listOf("102", "102"), numbers(table.active(0).energy))
        assertEquals(40, table.active(0).damage)
        assertEquals(listOf("99"), numbers(table.side(0).discard))
        assertEquals(listOf("98"), numbers(table.active(1).energy))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun trainersWithoutATargetArePlayedForNothing() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "65")),
            b.side(b.pokemon(2, "46", "98"), hand = "92 93 95", discard = ""))
        }
        for (number in listOf("92", "93", "95")) {
            assertEquals(listOf(null to false), offers(table, 1, number))
            table.play(1, number)
        }
        assertEquals(listOf("92", "93", "95"), numbers(table.side(1).discard))
        assertEquals(listOf("98"), numbers(table.active(1).energy))
        assertEquals(listOf(1, 2), listOf(0, 1).map { table.active(it).id })
        assertEquals(listOf("92", "93", "95").map { event(Happening.Trainer, 1, card = it) }, events(table))
    }

    @Test fun gustOfWindBringsUpTheChosenPokemonAndEndsConditions() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102"), a.pokemon(3, "44"), hand = "93", discard = ""),
            b.side(b.pokemon(2, "28", "98", damage = 20).copy(condition = Condition.Confused, poisoned = true, shieldUntil = 5),
                b.pokemon(4, "55"), b.pokemon(5, "46"), b.pokemon(6, "68")))
        }
        assertEquals(listOf(4 to true, 5 to true, 6 to true), offers(table, 0, "93"))
        table.play(0, "93", 5)
        assertEquals(5, table.active(1).id)
        assertEquals(listOf(4, 2, 6), table.side(1).bench.map { it.id })
        val growlithe = table.side(1).bench[1]
        assertEquals(listOf<Any?>(20, null, false, null), growlithe.run { listOf(damage, condition, poisoned, shieldUntil) })
        assertEquals(listOf("98"), numbers(growlithe.energy))
        assertEquals(1, table.active(0).id)
        assertEquals(listOf(event(Happening.Trainer, 0, 5, "93"), event(Happening.Active, 1, 5, "46")), events(table))
        table.choose(0, "attack:0")
        assertEquals(40, table.active(1).damage)
        assertWholeDecks(table.state)
    }

    @Test fun switchIsFreeAndEndsConditions() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "35 6", "102", damage = 50).copy(condition = Condition.Paralyzed, poisoned = true),
                a.pokemon(3, "44"), a.pokemon(4, "65", "102"), hand = "95", discard = ""),
            b.side(b.pokemon(2, "46"), b.pokemon(5, "28")))
        }
        assertEquals(listOf(3 to true, 4 to true), offers(table, 0, "95"))
        table.play(0, "95", 4)
        assertEquals(4, table.active(0).id)
        assertEquals(listOf(3, 1), table.side(0).bench.map { it.id })
        val gyarados = table.side(0).bench[1]
        assertEquals(listOf<Any?>(50, null, false), gyarados.run { listOf(damage, condition, poisoned) })
        assertEquals(listOf("102"), numbers(gyarados.energy))
        assertEquals(listOf("95"), numbers(table.side(0).discard))
        assertEquals(2, table.active(1).id)
        assertEquals(listOf(event(Happening.Trainer, 0, 4, "95"), event(Happening.Active, 0, 4, "65")), events(table))
        assertTrue("attack:0" in table.keys(0))
        assertWholeDecks(table.state)
    }

    @Test fun billDrawsTheNextTwoCardsAndOnlyTheirOwnerSeesThem() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), hand = "91 99", discard = ""), b.side(b.pokemon(2, "46")))
        }
        val deck = table.side(0).deck
        assertEquals(listOf(null to true), offers(table, 0, "91"))
        table.play(0, "91")
        assertEquals(deck.take(2), table.side(0).hand.drop(1))
        assertEquals(deck.drop(2), table.side(0).deck)
        assertEquals(listOf(event(Happening.Trainer, 0, card = "91"), event(Happening.Draw, 0, amount = 2)), events(table))
        assertEquals(3, phone(table, 0).hand.size)
        assertEquals(3, phone(table, 1).table!!.sides[0].hand)
        assertEquals(numbers(table.side(1).hand), phone(table, 1).hand.map { it.card })
        assertWholeDecks(table.state)
    }

    @Test fun billWithOneOrNoCardLeftDrawsWhatItCanAndTheMatchGoesOn() {
        val table = Table(5, 0) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), hand = "91 91", deck = 1), b.side(b.pokemon(2, "46")))
        }
        table.play(0, "91")
        assertEquals(listOf(0, 2), table.side(0).let { listOf(it.deck.size, it.hand.size) })
        assertEquals(event(Happening.Draw, 0, amount = 1), events(table).last())
        assertEquals(listOf(null to false), offers(table, 0, "91"))
        table.play(0, "91")
        assertEquals(event(Happening.Trainer, 0, card = "91"), events(table).last())
        assertNull(table.state.result)
        table.choose(0, "end")
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
    }

    @Test fun flareWithPlusPowerDoesFiftyToIvysaur() {
        val table = Table(6, 1) { a, b -> listOf(
            a.side(a.pokemon(1, "44 30")), b.side(b.pokemon(2, "28", "98 98"), b.pokemon(3, "46"), hand = "84", discard = ""))
        }
        assertEquals(listOf(null to true), offers(table, 1, "84"))
        table.play(1, "84")
        assertEquals(listOf("84"), numbers(table.active(1).plusPower))
        assertEquals(emptyList<Int>(), table.side(1).discard)
        assertEquals(listOf(event(Happening.Trainer, 1, card = "84"), event(Happening.Attach, 1, 2, "84")), events(table))
        assertEquals(1, phone(table, 0).table!!.sides[1].active!!.plusPower)
        assertWholeDecks(table.state)

        table.choose(1, "attack:0")
        assertEquals(50, table.active(0).damage)
        assertEquals(10, left(table, 0))
        assertEquals(emptyList<Int>(), table.active(1).plusPower)
        assertEquals(listOf("84"), numbers(table.side(1).discard))
        assertTrue(event(Happening.Discard, 1, 2, "84") in events(table))
        assertWholeDecks(table.state)
    }

    @Test fun plusPowerStaysOnItsPokemonAndLastsOneTurn() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "44 30")),
            b.side(b.pokemon(2, "66", "98 99"), b.pokemon(3, "28", "98 98"), hand = "84", discard = ""))
        }
        table.play(1, "84")
        table.choose(1, "retreat:3:Grass,Fire")
        assertEquals(listOf("84"), numbers(table.side(1).bench.single().plusPower))
        table.choose(1, "attack:0")
        assertEquals(40, table.active(0).damage)
        assertEquals(emptyList<Int>(), table.side(1).bench.single().plusPower)
        assertEquals("84", numbers(table.side(1).discard).last())
        assertWholeDecks(table.state)
    }

    @Test fun plusPowerIsDiscardedWhenTheTurnEndsWithoutAnAttack() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "44 30")),
            b.side(b.pokemon(2, "28", "98 98"), hand = "84", discard = ""))
        }
        table.play(1, "84")
        table.choose(1, "end")
        assertEquals(listOf("84"), numbers(table.side(1).discard))
        table.choose(0, "end")
        table.choose(1, "attack:0")
        assertEquals(40, table.active(0).damage)
    }

    @Test fun hornHazardWithPlusPowerDoesNothingOnTails() {
        val chance = Script(false)
        val table = Table(6, 1, chance) { a, b -> listOf(
            a.side(a.pokemon(1, "44")), b.side(b.pokemon(2, "55", "99"), hand = "84"))
        }
        table.play(1, "84")
        table.choose(1, "attack:0")
        assertEquals(0, table.active(0).damage)
        assertEquals("84", numbers(table.side(1).discard).last())
        chance.assertUsedUp()
    }

    @Test fun plusPowerAddsNothingToConfusionDamage() {
        val chance = Script(false)
        val table = Table(6, 1, chance) { a, b -> listOf(a.side(a.pokemon(1, "44")),
            b.side(b.pokemon(2, "68", "98 98").copy(condition = Condition.Confused), hand = "84"))
        }
        table.play(1, "84")
        table.choose(1, "attack:0")
        assertEquals(20, table.active(1).damage)
        assertEquals(0, table.active(0).damage)
        chance.assertUsedUp()
    }

    @Test fun plusPowerAddsNothingToTakeDownsDamageToItself() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "35 6")),
            b.side(b.pokemon(2, "28 23", "98 98 98 98"), hand = "84"))
        }
        table.play(1, "84")
        table.choose(1, "attack:1")
        assertEquals(90, table.active(0).damage)
        assertEquals(30, table.active(1).damage)
    }

    @Test fun plusPowerDoesNotGetPastStiffen() {
        val table = Table(6, 1) { a, b -> listOf(a.side(a.pokemon(1, "69 33").copy(shieldUntil = 6)),
            b.side(b.pokemon(2, "28", "98 98"), hand = "84"))
        }
        table.play(1, "84")
        table.choose(1, "attack:0")
        assertEquals(0, table.active(0).damage)
    }

    @Test fun switchFreesAPokemonWhoseRetreatFailed() {
        val table = Table(5, 0, Script(false)) { a, b -> listOf(
            a.side(a.pokemon(1, "65", "102").copy(condition = Condition.Confused), a.pokemon(3, "44"), hand = "95"),
            b.side(b.pokemon(2, "46")))
        }
        table.choose(0, "retreat:3:Water")
        assertEquals(1, table.active(0).id)
        table.play(0, "95", 3)
        assertEquals(3, table.active(0).id)
        assertNull(table.side(0).bench.single().condition)
    }

    private fun retrieval(hand: String, discard: String) = Table(6, 1) { a, b -> listOf(
        a.side(a.pokemon(1, "65")), b.side(b.pokemon(2, "46"), hand = hand, discard = discard))
    }

    @Test fun energyRetrievalTradesOneCardForUpToTwoEnergy() {
        val table = retrieval(hand = "81 98 24", discard = "98 94 99 98")
        val (_, energy, charmeleon) = table.side(1).hand
        val (fire, _, grass, otherFire) = table.side(1).discard
        assertEquals(listOf(null to true), offers(table, 1, "81"))
        table.play(1, "81")
        assertEquals(listOf(1 to Kind.Trade), table.kinds())
        assertEquals(listOf("card:$energy", "card:$charmeleon"), table.keys(1))
        assertPrivate(table, 1, Kind.Trade)

        table.choose(1, "card:$energy")
        assertEquals(listOf(1 to Kind.Retrieve), table.kinds())
        assertEquals(listOf("card:$fire", "card:$grass", "card:$otherFire"), table.keys(1))
        assertPrivate(table, 1, Kind.Retrieve)
        val ask = table.state.asks.single()
        assertEquals(listOf(0, 2), listOf(ask.min, ask.max))
        assertFalse(table.game.answer(ask.id, 1, table.keys(1)))
        assertFalse(table.game.answer(ask.id, 1, listOf("card:$energy")))

        table.choose(1, "card:$grass", "card:$otherFire")
        assertEquals(listOf(charmeleon, grass, otherFire), table.side(1).hand)
        assertEquals(listOf("98", "94", "81", "98"), numbers(table.side(1).discard))
        assertEquals(energy, table.side(1).discard.last())
        assertEquals(
            listOf(event(Happening.Trainer, 1, card = "81"), event(Happening.Retrieve, 1, card = "99"), event(Happening.Retrieve, 1, card = "98")),
            events(table))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }

    @Test fun energyRetrievalMayTakeNothingBack() {
        val table = retrieval(hand = "81 24", discard = "98")
        table.play(1, "81")
        table.choose(1, table.keys(1).single())
        table.choose(1)
        assertEquals(emptyList<Int>(), table.side(1).hand)
        assertEquals(listOf("98", "81", "24"), numbers(table.side(1).discard))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
    }

    @Test fun energyRetrievalAsTheOnlyCardInHandIsNotOffered() {
        assertEquals(emptyList<String>(), retrieval(hand = "81", discard = "98 98").plays(1, "81"))
    }

    @Test fun energyRetrievalWithoutEnergyInTheDiscardPileStillCostsACard() {
        val table = retrieval(hand = "81 98 24", discard = "94")
        assertEquals(listOf(null to false), offers(table, 1, "81"))
        table.play(1, "81")
        assertEquals(listOf(1 to Kind.Trade), table.kinds())
        table.choose(1, "card:${table.inHand(1, "98")}")
        assertEquals(listOf("24"), numbers(table.side(1).hand))
        assertEquals(listOf("94", "81", "98"), numbers(table.side(1).discard))
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
    }

    @Test fun lassShowsBothHandsAndThenShufflesEveryTrainerAway() {
        val chance = Script(tops = listOf("95 91 93", "81 94"))
        val table = Table(6, 1, chance) { a, b -> listOf(
            a.side(a.pokemon(1, "65"), hand = "99 91 93 95 17", discard = ""),
            b.side(b.pokemon(2, "46"), hand = "98 75 94 81", discard = ""))
        }
        val decks = table.state.sides.map { it.deck }
        val trainers = listOf(table.side(0).hand.slice(1..3), table.side(1).hand.slice(2..3))
        table.play(1, "75")
        assertEquals(setOf(0 to Kind.Lass, 1 to Kind.Lass), table.kinds().toSet())
        assertEquals(listOf("98", "94", "81"), phone(table, 0).ask!!.shown)
        assertEquals(listOf("99", "91", "93", "95", "17"), phone(table, 1).ask!!.shown)
        for (player in 0..1) assertEquals(listOf("seen"), phone(table, player).ask!!.options.map { it.key })
        assertTrue(board(table).asks.all { it.shown.isEmpty() && it.options.isEmpty() })

        table.choose(0, "seen")
        assertEquals(listOf(1 to Kind.Lass), table.kinds())
        assertNull(phone(table, 0).ask)
        assertEquals(decks, table.state.sides.map { it.deck })
        table.choose(1, "seen")
        chance.assertUsedUp()
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertEquals(listOf("99", "17"), numbers(table.side(0).hand))
        assertEquals(listOf("98"), numbers(table.side(1).hand))
        assertEquals(listOf(3, 2), listOf(0, 1).map { table.side(it).deck.size - decks[it].size })
        for (player in 0..1) assertEquals((decks[player] + trainers[player]).toSet(), table.side(player).deck.toSet())
        assertEquals(listOf("95", "91", "93"), numbers(table.side(0).deck.take(3)))
        assertEquals(listOf("81", "94"), numbers(table.side(1).deck.take(2)))
        assertEquals(listOf("75"), numbers(table.side(1).discard))
        assertEquals(listOf(event(Happening.Trainer, 1, card = "75")), events(table))
        assertNull(phone(table, 0).ask)
        assertEquals(emptyList<String>(), phone(table, 1).ask!!.shown)
        assertWholeDecks(table.state)
    }

    @Test fun lassStillWaitsForBothWhenAHandIsEmpty() {
        val table = Table(6, 1, Dice(1)) { a, b -> listOf(
            a.side(a.pokemon(1, "65")), b.side(b.pokemon(2, "46"), hand = "75"))
        }
        table.play(1, "75")
        for (player in 0..1) table.choose(player, "seen")
        assertEquals(listOf(1 to Kind.Menu), table.kinds())
        assertWholeDecks(table.state)
    }
}
