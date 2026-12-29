package pokemon

import java.io.File
import kotlinx.serialization.decodeFromString
import org.junit.Assert.assertEquals

val BOOK = CardBook(File("../../cards.json").readText(), File("../../decks.json").readText())
val FIRST_DECKS = listOf("Overgrowth", "Brushfire")

fun Match.chooseDecks(vararg tokens: String, decks: List<String> = FIRST_DECKS) {
    for (token in tokens) {
        val side = json.decodeFromString<PhoneView>(phone("status", token).body).player
        assertEquals(200, phone("deck", token, "$side ${decks[side]}").status)
    }
}

val DEALT = FIRST_DECKS.flatMap(BOOK::deck)

class Moment(val name: String, val state: State?, val aim: Aim? = null)

class Rehearsal(states: List<State>, override val cards: List<CardDef> = DEALT) : Engine {
    private val left = states.toMutableList()
    override val state get() = left.first()

    override fun answer(ask: Int, player: Int, picks: List<String>): Boolean {
        val open = state.asks.find { it.id == ask } ?: return false
        if (!open.accepts(player, picks)) return false
        val rest = state.asks - open
        if (rest.isEmpty() && left.size > 1) left.removeAt(0)
        else left[0] = state.copy(asks = rest, step = state.step + 1)
        return true
    }
}

private class Pile(player: Int) {
    private val left = DEALT.indices.filter { it / 60 == player }.toMutableList()

    fun take(numbers: String) = numbers.split(" ").filter { it.isNotEmpty() }.map { number ->
        left.first { DEALT[it].number == number }.also { left.remove(it) }
    }

    fun prizes(taken: Int, of: Int = 6) = List(of) { if (it < taken) null else left.removeAt(left.lastIndex) }

    fun deck(): List<Int> = left.toList()
}

private fun Pile.pokemon(id: Int, stack: String, energy: String = "", damage: Int = 0) =
    InPlay(id, take(stack), take(energy), damage = damage)

private fun Pile.side(discard: String, hand: List<Int>, active: InPlay?, bench: List<InPlay>,
                      taken: Int = 0, energyTurn: Int): Side {
    val gone = take(discard)
    val prizes = prizes(taken)
    return Side(deck(), hand, prizes, gone, active, bench, energyTurn)
}

private fun setup(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = Side(hand = a.take("65 35 99 99 102 94"), active = a.pokemon(1, "44"), deck = a.deck())
    val far = Side(hand = b.take("46 28 69 98 98 99 94"), deck = b.deck())
    return State(listOf(near, far), asks = listOf(
        Ask(2, 1, Kind.Active, far.hand.take(3).map(::PickCard)),
        Ask(3, 0, Kind.Bench, near.hand.take(2).map(::PickCard), 0, 5)
    ), step = 1, nextAsk = 4, nextPokemon = 2)
}

private fun turn(): State {
    val (a, b) = List(2) { Pile(it) }
    val ivysaur = a.pokemon(1, "44 30", "99 99 102", damage = 40)
    val bench = listOf(a.pokemon(3, "65", "102"), a.pokemon(4, "35"))
    val hand = a.take("99 102 64 6 94 33")
    val near = a.side("", hand, ivysaur, bench, energyTurn = 3)
    val far = b.side("", b.take("98 24 75 99"), b.pokemon(2, "28", "98 98", damage = 30),
        listOf(b.pokemon(5, "46", "98"), b.pokemon(6, "68")), energyTurn = 4)
    val (grass, water, starmie, gyarados, potion) = hand
    val options = listOf(grass, water).flatMap { card -> listOf(1, 3, 4).map { Play(card, it) } } +
        Play(starmie, 3) + Play(gyarados, 4) +
        Play(potion, 1) + Play(potion, 3, effect = false) + Play(potion, 4, effect = false) +
        Attack(0) +
        listOf(3, 4).flatMap { target -> listOf(Energy.Grass, Energy.Water).map { Retreat(target, listOf(EnergyCard(it))) } } +
        EndTurn
    return State(listOf(near, far), turn = 5, player = 0, phase = Phase.Turn, asks = listOf(Ask(20, 0, Kind.Menu, options)),
        events = listOf(
            Event(31, Happening.Attack, 1, pokemon = 2, text = "Flare"),
            Event(32, Happening.Damage, 0, pokemon = 1, amount = 40, text = "attack"),
            Event(33, Happening.Turn, 0, amount = 5),
            Event(34, Happening.Draw, 0, amount = 1)
        ), step = 17, nextAsk = 21, nextPokemon = 7, nextEvent = 35)
}

private fun lure(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = a.side("", a.take("99 102 91"), a.pokemon(1, "44 30", "99 99 102", damage = 40),
        listOf(a.pokemon(3, "65 64", "102 102"), a.pokemon(4, "35")), energyTurn = 5)
    val far = b.side("94", b.take("98 24 93"), b.pokemon(6, "68 12", "98 98"),
        listOf(b.pokemon(5, "46", "98")), energyTurn = 6)
    return State(listOf(near, far), turn = 6, player = 1, phase = Phase.Turn,
        asks = listOf(Ask(26, 1, Kind.Lure, listOf(PickPokemon(3), PickPokemon(4)))),
        events = listOf(
            Event(43, Happening.Attach, 1, pokemon = 6, card = "98"),
            Event(44, Happening.Attack, 1, pokemon = 6, text = "Lure")
        ), step = 23, nextAsk = 27, nextPokemon = 7, nextEvent = 45)
}

private fun knockout(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = a.side("91 35", a.take("99 102 91 93"), null,
        listOf(a.pokemon(3, "65 64", "102 102"), a.pokemon(1, "44 30", "99 99 102", damage = 40)), energyTurn = 7)
    val far = b.side("94 98", b.take("98 24"), b.pokemon(2, "28 23", "98 98 98", damage = 40),
        listOf(b.pokemon(5, "46", "98"), b.pokemon(6, "68 12", "98 98")), taken = 1, energyTurn = 8)
    return State(listOf(near, far), turn = 8, player = 1, phase = Phase.Turn, asks = listOf(
        Ask(35, 1, Kind.Prize, (1..5).map(::PickPrize)),
        Ask(36, 0, Kind.Replace, listOf(PickPokemon(3), PickPokemon(1)))
    ), events = listOf(
        Event(58, Happening.Attack, 1, pokemon = 2, text = "Flamethrower"),
        Event(59, Happening.Discard, 1, pokemon = 2, card = "98"),
        Event(60, Happening.Damage, 0, pokemon = 4, amount = 50, text = "attack"),
        Event(61, Happening.KnockOut, 0, pokemon = 4, card = "35")
    ), step = 31, nextAsk = 37, nextPokemon = 7, nextEvent = 62)
}

private fun lass(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = a.side("91 35 93", a.take("99 91 93 95 17"), a.pokemon(3, "65 64", "102 102"),
        listOf(a.pokemon(1, "44 30", "99 99 102", damage = 40)), taken = 1, energyTurn = 9)
    val far = b.side("94 98 98 68 12 98 98 75", b.take("98 94 94 81"), b.pokemon(2, "28 23", "98 98", damage = 40),
        listOf(b.pokemon(5, "46", "98")), taken = 1, energyTurn = 8)
    return State(listOf(near, far), turn = 10, player = 1, phase = Phase.Turn, asks = listOf(
        Ask(44, 0, Kind.Lass, listOf(Seen), shown = far.hand),
        Ask(45, 1, Kind.Lass, listOf(Seen), shown = near.hand)
    ), events = listOf(
        Event(75, Happening.Turn, 1, amount = 10),
        Event(76, Happening.Draw, 1, amount = 1),
        Event(77, Happening.Trainer, 1, card = "75")
    ), step = 40, nextAsk = 46, nextPokemon = 7, nextEvent = 78)
}

private fun coin(): State {
    val (a, b) = List(2) { Pile(it) }
    val active = a.pokemon(3, "65 64", "102 102", damage = 30).copy(condition = Condition.Confused, poisoned = true)
    val near = a.side("91 35 93", a.take("99 91 102"), active, listOf(a.pokemon(1, "44 30", "99 99 102", damage = 40)),
        taken = 1, energyTurn = 11)
    val far = b.side("94 98 98 68 12 98 98 75 81 46 98", b.take("98 94"), b.pokemon(7, "55", "99"), listOf(b.pokemon(2, "28 23", "98 98", damage = 40)),
        taken = 1, energyTurn = 12)
    val (grass, bill, water) = near.hand
    val options = listOf(grass, water).flatMap { card -> listOf(3, 1).map { Play(card, it) } } + Play(bill) +
        Attack(0) + Retreat(1, listOf(EnergyCard(Energy.Water))) + EndTurn
    return State(listOf(near, far), turn = 13, player = 0, phase = Phase.Turn, asks = listOf(Ask(52, 0, Kind.Menu, options)),
        events = listOf(
            Event(90, Happening.Attack, 1, pokemon = 7, text = "Horn Hazard"),
            Event(91, Happening.Coins, 1, coins = listOf(true), text = "Horn Hazard"),
            Event(92, Happening.Damage, 0, pokemon = 3, amount = 30, text = "attack"),
            Event(93, Happening.Turn, 0, amount = 13),
            Event(94, Happening.Draw, 0, amount = 1)
        ), step = 47, nextAsk = 53, nextPokemon = 8, nextEvent = 95)
}

private fun result(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = a.side("91 35 93 65 64 102 102 90 90 94 69 33 17 99 99 99", a.take("99 91 102 95"), a.pokemon(4, "35 6", "102 102 102 102", damage = 30),
        listOf(a.pokemon(1, "44 30", "99 99 102", damage = 40)), taken = 6, energyTurn = 31)
    val far = b.side("94 98 98 68 12 98 98 75 81 46 98 55 99 28 23 98 98 84 92 93", b.take("98 94 99"), null, listOf(b.pokemon(5, "46 24", "98 98")), taken = 3, energyTurn = 30)
    return State(listOf(near, far), turn = 31, player = 0, phase = Phase.Over, result = Result(0, listOf(Reason.Prizes)),
        events = listOf(
            Event(210, Happening.Attack, 0, pokemon = 4, text = "Dragon Rage"),
            Event(211, Happening.Damage, 1, pokemon = 2, amount = 100, text = "attack"),
            Event(212, Happening.KnockOut, 1, pokemon = 2, card = "23"),
            Event(213, Happening.Prize, 0, amount = 5),
            Event(214, Happening.Win, 0)
        ), step = 118, nextAsk = 131, nextPokemon = 9, nextEvent = 215)
}

val MOMENTS = turn().let { main ->
    val potion = main.sides[0].hand.first { DEALT[it].name == "Potion" }
    listOf(Moment("lobby", null), Moment("setup", setup()), Moment("turn", main),
        Moment("aiming", main, Aim(4, 0, 20, potion)), Moment("lure", lure()), Moment("knockout", knockout()),
        Moment("lass", lass()), Moment("coin", coin()), Moment("result", result()))
}

private fun mulligan(): State {
    val (a, b) = List(2) { Pile(it) }
    val near = Side(hand = a.take("44 65 99 99 102 94 91"), deck = a.deck())
    val far = Side(hand = b.take("98 98 98 24 75 94 99"), deck = b.deck())
    return State(listOf(near, far), asks = listOf(Ask(1, 0, Kind.Mulligan, listOf(Seen), shown = far.hand)),
        events = listOf(Event(1, Happening.Mulligan, 1)), nextAsk = 2, nextEvent = 2)
}

private fun bonus() = mulligan().copy(asks = listOf(Ask(2, 0, Kind.Bonus, (0..2).map(::PickNumber))), nextAsk = 3)

private fun picking(kind: Kind): State {
    val before = lass()
    val (near, far) = before.sides
    val ask = when (kind) {
        Kind.Trade -> Ask(60, 1, kind, far.hand.map(::PickCard))
        Kind.Retrieve -> Ask(61, 1, kind, far.discard.filter { DEALT[it].name == "Fire Energy" }.map(::PickCard), 0, 2)
        else -> Ask(62, 1, kind, listOf(Energy.Grass, Energy.Water).map { PickEnergy(near.bench[0].id, EnergyCard(it)) })
    }
    return before.copy(asks = listOf(ask), nextAsk = 63)
}

private fun lassWithoutCards(): State {
    val before = lass()
    val (near, far) = before.sides
    return before.copy(sides = listOf(near, far.copy(deck = far.deck + far.hand, hand = emptyList())), asks = listOf(
        Ask(46, 0, Kind.Lass, listOf(Seen)), Ask(47, 1, Kind.Lass, listOf(Seen), shown = near.hand)
    ), nextAsk = 48)
}

private fun paralyzed(): State {
    val before = coin()
    val (near, far) = before.sides
    val menu = before.asks.single()
    return before.copy(sides = listOf(near.copy(active = near.active!!.copy(condition = Condition.Paralyzed)), far),
        asks = listOf(menu.copy(id = 51, options = menu.options.filter { it !is Attack && it !is Retreat })))
}

// Not in MOMENTS, because the table would need a committed sample for each.
val PHONE_MOMENTS = listOf(Moment("mulligan", mulligan()), Moment("bonus", bonus()), Moment("trade", picking(Kind.Trade)),
    Moment("retrieve", picking(Kind.Retrieve)), Moment("energy", picking(Kind.Energy)),
    Moment("lass-empty", lassWithoutCards()), Moment("paralyzed", paralyzed()))
