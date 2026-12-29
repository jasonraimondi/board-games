package pokemon

import java.util.Random
import kotlin.math.pow

/** The name of the seat that the computer plays. [Seats] refuses it to people, so views and screens can go by it. */
const val COMPUTER = "Computer"

private const val WORLDS = 8
private const val MOST_CHOICES = 80
private const val MOST_ANSWERS = 120
private const val TURNS_AHEAD = 2

private const val WIN = 10_000.0
private const val PRIZE = 90.0
private const val IN_PLAY = 15.0
private const val PER_STAGE = 12.0
private const val HP = 0.35
private const val USUAL_HP = 60
private const val EFFECT = 12.0
private const val BENCHED_ATTACK = 0.7
private const val PER_MISSING_ENERGY = 0.55
private const val SPARE_ENERGY = 2.0
private const val AFFLICTED = 12.0
private const val CANNOT_ATTACK = 15.0
private const val NO_BENCH = 40.0
private const val TRAINER_IN_HAND = 6.0
private const val ENERGY_IN_HAND = 1.5
private const val POKEMON_IN_HAND = 3.0
private const val NEXT_CARD_IN_HAND = 0.85
private const val LOW_DECK = 45
private const val PER_CARD_BELOW_LOW_DECK = 8.0
private const val TURNS_PER_PRIZE = 2
private const val SPARE_TURNS = 10
private const val MISSING_TURN = 3.0
private const val ROLLOUT_BENCH = 3

/**
 * Chooses among the legal answers by trying each one on copies of the match. Every copy deals the cards that [player] cannot see
 * at random and plays quickly through the next turns, by the real rules. After [patience] milliseconds it begins no further copy.
 */
class Computer(private val decks: List<List<CardDef>>, private val player: Int, private val patience: Long = Long.MAX_VALUE) {
    private val cards = decks.flatten()

    fun decide(state: State): List<String> {
        val known = known(state)
        val ask = known.asks.first { it.player == player }
        val began = System.nanoTime()
        val choices = choices(known, ask)
        if (choices.size == 1) return choices.single()
        val outlooks = DoubleArray(choices.size)
        for (n in 0 until WORLDS) {
            if (n > 0 && (System.nanoTime() - began) / 1_000_000 >= patience) break
            val random = Random(state.step * 7919L + n)
            val world = deal(known, ask, random)
            val seed = random.nextLong()
            choices.forEachIndexed { i, picks -> outlooks[i] += outlook(world, seed, ask, picks) }
        }
        return choices[outlooks.indices.maxByOrNull { outlooks[it] }!!]
    }

    /** The match without anything [player] may not see: hidden cards of one side lie sorted in its deck, and only their number is kept elsewhere. */
    private fun known(state: State): State {
        val setup = state.phase == Phase.Setup
        return state.copy(
            events = emptyList(),
            asks = state.asks.filter { it.player == player || !setup },
            sides = state.sides.mapIndexed { owner, side ->
                val theirs = owner != player
                val faceDown = if (theirs && setup) side.inPlay().flatMap { it.stack } else emptyList()
                val held = if (theirs) side.hand + faceDown else emptyList()
                val hidden = (side.deck + side.prizes.filterNotNull() + held).sorted()
                side.copy(
                    deck = hidden,
                    hand = if (theirs) List(held.size) { UNKNOWN } else side.hand,
                    prizes = side.prizes.map { if (it == null) null else UNKNOWN },
                    active = side.active.takeIf { faceDown.isEmpty() },
                    bench = if (faceDown.isEmpty()) side.bench else emptyList()
                )
            }
        )
    }

    private fun deal(known: State, ask: Ask, random: Random): State {
        val offered = ask.options.filterIsInstance<PickCard>().map { it.card }.toSet()
        val opening = ask.kind == Kind.Active || ask.kind == Kind.Bench
        var next = known.nextPokemon
        val sides = known.sides.mapIndexed { owner, side ->
            val hidden = side.deck.shuffled(random).toMutableList()
            fun take(count: Int, from: List<Int> = hidden) = from.take(count).also { hidden -= it.toSet() }
            val lead = if (opening && owner != player) take(1, hidden.filter(::isBasic)).single() else null
            val prizes = take(side.prizes.count { it != null }, hidden.filter { it !in offered }).iterator()
            side.copy(
                prizes = side.prizes.map { if (it == null) null else prizes.next() },
                hand = if (owner == player) side.hand else take(side.hand.size - if (lead == null) 0 else 1),
                active = if (lead == null) side.active else InPlay(next++, listOf(lead)),
                deck = hidden
            )
        }
        return known.copy(sides = sides, nextPokemon = next)
    }

    /** Without plays that do nothing, and without what could go back and forth forever: a second retreat in one turn, or damage that moves twice. */
    private fun choices(state: State, ask: Ask): List<List<String>> {
        val side = state.sides[ask.player]
        fun sensible(option: Option) = when (option) {
            is Play -> option.effect
            is Retreat -> side.retreatTurn != state.turn
            is Swap -> side.inPlay().first { it.id == option.from }.swapTurn != state.turn &&
                ask.options.none { it is Swap && it.from == option.from && it.to == option.to && it.amount > option.amount }
            else -> true
        }
        val options = ask.options.filter(::sensible).sortedBy { it is Play || it is Retreat || it is Swap }
        val alike = options.groupBy(::looks)
        var sets = listOf(emptyList<Option>())
        val found = mutableListOf(sets)
        repeat(minOf(ask.max, options.size)) {
            sets = sets.flatMap { set ->
                alike.values.mapNotNull { same -> same.firstOrNull { it !in set } }.map { set + it }
            }.distinctBy { set -> set.map { looks(it).toString() }.sorted() }.take(MOST_CHOICES)
            found += sets
        }
        return found.drop(ask.min).reversed().flatten().take(MOST_CHOICES).map { set -> set.map { it.key } }
    }

    private fun looks(option: Option): Any = when (option) {
        is Play -> listOf(cards[option.card].number, option.target)
        is PickCard -> cards[option.card].number
        is PickPrize -> PickPrize::class
        else -> option
    }

    private fun outlook(world: State, seed: Long, ask: Ask, picks: List<String>): Double {
        val tried = after(world, seed, ask, picks)
        val goesOn = tried.player == player && tried.turn == world.turn && world.phase == Phase.Turn
        val end = world.turn + TURNS_AHEAD + if (world.phase == Phase.Setup) 1 else 0
        return value(carriedOn(if (goesOn) withBestTrainer(tried, seed) else tried, seed, end))
    }

    private fun after(state: State, seed: Long, ask: Ask, picks: List<String>) =
        Game(decks, Dice(seed), state).also { check(it.answer(ask.id, ask.player, picks)) }.state

    private fun carriedOn(state: State, seed: Long, end: Int): State {
        val game = Game(decks, Dice(seed), state)
        var answers = 0
        while (game.state.result == null && game.state.turn < end && answers++ < MOST_ANSWERS) {
            val open = game.state.asks.first()
            check(game.answer(open.id, open.player, instinct(game.state, open)))
        }
        return game.state
    }

    /** With one more Trainer, if that makes the turn better. Without this look ahead, a card that only finds another card would seem to gain nothing. */
    private fun withBestTrainer(state: State, seed: Long): State {
        val ask = state.asks.firstOrNull() ?: return state
        fun best(states: List<State>) = states.maxByOrNull { value(carriedOn(it, seed, state.turn + 1)) }!!
        return when (ask.kind) {
            Kind.Menu -> {
                val trainers = ask.options.filter { it is Play && cards[it.card].kind == CardKind.Trainer }
                best(choices(state, ask.copy(options = trainers)).map { after(state, seed, ask, it) } + state)
            }
            Kind.Find, Kind.Search, Kind.Fetch -> best(choices(state, ask).map { withBestTrainer(after(state, seed, ask, it), seed) })
            else -> withBestTrainer(after(state, seed, ask, instinct(state, ask)), seed)
        }
    }

    /** A quick, sensible answer for either side, to carry a tried match on. */
    private fun instinct(state: State, ask: Ask): List<String> {
        if (ask.kind == Kind.Menu) return listOf(act(state, ask).key)
        val side = state.sides[ask.player]
        fun appeal(option: Option): Double = when (option) {
            is PickPokemon -> side.bench.find { it.id == option.id }?.let { strength(it, state.sides[1 - ask.player].active) }
                ?: -left(state.sides[1 - ask.player].inPlay().first { it.id == option.id }).toDouble()
            is PickCard -> cards[option.card].hp * if (state.phase == Phase.Turn && option.card in side.hand) -1.0 else 1.0
            is PickEnergies -> option.cards.sumOf { it.units }.toDouble()
            is PickType -> typeAppeal(state, ask, option)
            is PickNumber -> option.n.toDouble()
            else -> 0.0
        }
        return ask.options.sortedByDescending(::appeal).take(ask.max).map { it.key }
    }

    private fun typeAppeal(state: State, ask: Ask, option: PickType): Double {
        val type = option.type
        if (ask.kind == Kind.Buzzap) {
            val holder = state.sides[ask.player].inPlay().first { it.id == option.pokemon }
            return top(holder).attacks.maxOf { attack -> attack.cost.count { it == type } - units(holder, type) }.toDouble()
        }
        val attackers = if (ask.kind == Kind.Weakness) state.sides[ask.player].inPlay() else listOf(state.sides[1 - ask.player].active!!)
        return attackers.count { top(it).type == type }.toDouble()
    }

    private fun act(state: State, menu: Ask): Option {
        val side = state.sides[menu.player]
        val active = side.active!!
        val foe = state.sides[1 - menu.player].active!!
        fun gain(play: Play): Double {
            val def = cards[play.card]
            if (def.kind == CardKind.Trainer) return 0.0
            if (play.target == null) return if (side.bench.size < ROLLOUT_BENCH) IN_PLAY else 0.0
            val target = side.inPlay().first { it.id == play.target }
            val after = if (def.kind == CardKind.Energy) target.copy(energy = target.energy + play.card)
                else target.copy(stack = target.stack + play.card)
            val against = foe.takeIf { target.id == active.id }
            return strength(after, against) - strength(target, against) - if (def.kind == CardKind.Energy) SPARE_ENERGY else 0.0
        }
        val play = menu.options.filterIsInstance<Play>().maxByOrNull(::gain)
        if (play != null && gain(play) > 0) return play
        val attacks = menu.options.filterIsInstance<Attack>()
        if (attacks.isNotEmpty()) return attacks.maxByOrNull { power(top(active).attacks[it.index], active, foe) }!!
        val ready = menu.options.filterIsInstance<Retreat>().filter { retreat ->
            val next = side.bench.first { it.id == retreat.target }
            top(next).attacks.any { missing(it, next) == 0 && power(it, next, foe) > 0 }
        }
        return ready.firstOrNull() ?: EndTurn
    }

    private fun value(state: State): Double {
        state.result?.let { return if (it.winner == player) WIN else -WIN }
        return worth(state, player) - worth(state, 1 - player)
    }

    private fun worth(state: State, owner: Int): Double {
        val side = state.sides[owner]
        return side.bench.sumOf { strength(it, null) } +
            (side.active?.let { strength(it, state.sides[1 - owner].active) } ?: 0.0) +
            hand(side.hand) -
            PRIZE * side.prizes.count { it != null } -
            (if (side.bench.isEmpty()) NO_BENCH else 0.0) -
            PER_CARD_BELOW_LOW_DECK * maxOf(0, LOW_DECK - side.deck.size) -
            MISSING_TURN * missingTurns(side).pow(2)
    }

    /** Each turn draws a card. So many turns are too few to take the Prizes that are left. */
    private fun missingTurns(side: Side) =
        maxOf(0, TURNS_PER_PRIZE * side.prizes.count { it != null } + SPARE_TURNS - side.deck.size).toDouble()

    private fun canAttack(pokemon: InPlay) = top(pokemon).attacks.any { missing(it, pokemon) == 0 && power(it, pokemon, null) > 0 }

    /** Each further card is worth less, so that a full hand gladly pays with its worst cards. */
    private fun hand(cards: List<Int>) = cards.map(::held).sortedDescending().withIndex().sumOf { (i, worth) -> worth * NEXT_CARD_IN_HAND.pow(i) }

    private fun held(card: Int) = when (cards[card].kind) {
        CardKind.Trainer -> TRAINER_IN_HAND
        CardKind.Energy -> ENERGY_IN_HAND
        CardKind.Pokemon -> POKEMON_IN_HAND
    }

    /** What a Pokémon is good for. With [foe] it is Active and fights that Pokémon. */
    private fun strength(pokemon: InPlay, foe: InPlay?): Double {
        val attack = top(pokemon).attacks.maxOfOrNull { power(it, pokemon, foe) * PER_MISSING_ENERGY.pow(missing(it, pokemon)) } ?: 0.0
        val afflictions = listOf(pokemon.condition != null, pokemon.poisoned).count { it }
        return IN_PLAY + PER_STAGE * top(pokemon).stage + HP * left(pokemon) + attack * (if (foe == null) BENCHED_ATTACK else 1.0) +
            SPARE_ENERGY * units(pokemon) - AFFLICTED * afflictions - (if (foe != null && !canAttack(pokemon)) CANNOT_ATTACK else 0.0)
    }

    private fun power(attack: AttackInfo, attacker: InPlay, foe: InPlay?): Double {
        val rules = ATTACKS[top(attacker).number to attack.name]
        val useless = rules != null && (rules.once && attacker.usedUp || rules.onlyAsleep && foe != null && foe.condition != Condition.Asleep)
        if (!attack.built || useless) return 0.0
        val spare = (rules?.damage as? Damage.MorePerSpareEnergy)?.let { spareDamage(it, attack.cost, attacker.energyCards(cards)) } ?: 0
        val half = if (rules?.damage == Damage.HalfOfWhatIsLeft) halfOf(foe?.let(::left) ?: USUAL_HP) else 0
        val base = attack.base + spare + half
        val damage = if (foe == null) base else attackDamage(base, top(attacker), top(foe).asIn(foe), attacker.plusPower.size)
        return damage + if (attack.text.isEmpty()) 0.0 else EFFECT
    }

    private fun missing(attack: AttackInfo, pokemon: InPlay): Int {
        val typed = attack.cost.filter { it != Energy.Colorless }.distinct()
            .sumOf { type -> maxOf(0, attack.cost.count { it == type } - units(pokemon, type)) }
        return maxOf(typed, attack.cost.size - units(pokemon))
    }

    private fun units(pokemon: InPlay, type: Energy? = null) =
        pokemon.energyCards(cards).filter { type == null || it.type == type }.sumOf { it.units }

    private fun top(pokemon: InPlay) = cards[pokemon.stack.last()]
    private fun left(pokemon: InPlay) = maxOf(0, top(pokemon).hp - pokemon.damage)
    private fun isBasic(card: Int) = cards[card].kind == CardKind.Pokemon && cards[card].stage == 0

    private companion object {
        const val UNKNOWN = -1
    }
}
