package pokemon

import kotlinx.serialization.Serializable

enum class Energy { Grass, Fire, Water, Lightning, Psychic, Fighting, Colorless }

/** What tells attached Energy cards apart. A card worth two Energy reads as its type and a 2, also in keys and views. */
data class EnergyCard(val type: Energy, val units: Int = 1) : Comparable<EnergyCard> {
    override fun compareTo(other: EnergyCard) = compareValuesBy(this, other, { it.type }, { it.units })
    override fun toString() = if (units == 1) type.name else "$type$units"
}

const val BUZZAP_UNITS = 2

enum class Condition { Confused, Paralyzed, Asleep }
enum class Lasting(val label: String) {
    Barrier("Barrier"), Harden("Harden"), SandAttack("Sand-attack"), DestinyBond("Destiny Bond")
}
enum class Phase { Setup, Turn, Over }
enum class Reason { Prizes, NoPokemon, EmptyDeck }
enum class Kind { Mulligan, Bonus, Active, Bench, Menu, Prize, Replace, Lure, Energy, Trade, Retrieve, Lass, Discard, Search, Target, Strip, Find, Offer, Fetch, Weakness, Resistance, Return, Buzzap }

data class Ask(
    val id: Int,
    val player: Int,
    val kind: Kind,
    val options: List<Option>,
    val min: Int = 1,
    val max: Int = 1,
    val shown: List<Int> = emptyList()
) {
    fun accepts(player: Int, picks: List<String>) = player == this.player && picks.size in min..max &&
        picks.distinct().size == picks.size && options.map { it.key }.containsAll(picks)
}

sealed interface Option { val key: String }

/** [power] is the Pokémon Power that allows it, so that it does not use up the turn's Energy card. */
data class Play(val card: Int, val target: Int? = null, val effect: Boolean = true, val loses: Boolean = false, val power: String? = null) : Option {
    override val key = listOfNotNull("play", card, target).joinToString(":")
}
data class Attack(val index: Int) : Option { override val key = "attack:$index" }
data class Retreat(val target: Int, val pay: List<EnergyCard>) : Option {
    override val key = "retreat:$target" + if (pay.isEmpty()) "" else pay.joinToString(",", ":")
}
/** Moves [amount] damage between two Pokémon of one side. */
data class Swap(val from: Int, val to: Int, val amount: Int) : Option { override val key = "swap:$from:$to:$amount" }
/** Turns the Pokémon [from] into Energy for [to]. */
data class Buzz(val from: Int, val to: Int, val loses: Boolean) : Option { override val key = "buzzap:$from:$to" }
data object EndTurn : Option { override val key = "end" }
data class PickCard(val card: Int) : Option { override val key = "card:$card" }
data class PickPokemon(val id: Int) : Option { override val key = "pokemon:$id" }
data class PickEnergy(val pokemon: Int, val card: EnergyCard) : Option { override val key = "energy:$pokemon:$card" }
data class PickEnergies(val pokemon: Int, val cards: List<EnergyCard>) : Option {
    override val key = "energies:$pokemon" + if (cards.isEmpty()) "" else cards.joinToString(",", ":")
}
data class PickType(val type: Energy, val pokemon: Int, val units: Int = 1) : Option { override val key = "type:$type" }
data class PickPrize(val slot: Int) : Option { override val key = "prize:$slot" }
data class PickNumber(val n: Int) : Option { override val key = "number:$n" }
data object Seen : Option { override val key = "seen" }

data class InPlay(
    val id: Int,
    val stack: List<Int>,
    val energy: List<Int> = emptyList(),
    val plusPower: List<Int> = emptyList(),
    val damage: Int = 0,
    val condition: Condition? = null,
    val poisoned: Boolean = false,
    val shieldUntil: Int? = null,
    val enteredTurn: Int = 0,
    val evolvedTurn: Int? = null,
    val failedRetreatTurn: Int? = null,
    val defenders: List<Int> = emptyList(),
    val effects: Map<Lasting, Int> = emptyMap(),
    val usedUp: Boolean = false,
    val doomed: Boolean = false,
    val weakness: Energy? = null,
    val resistance: Energy? = null,
    /** The last turn in which Damage Swap put damage here. */
    val swapTurn: Int? = null,
    /** The type that an Electrode among [energy] gives since its Buzzap. */
    val buzzed: Map<Int, Energy> = emptyMap()
) {
    fun energyCards(cards: List<CardDef>) = energy.map { card -> buzzed[card]?.let { EnergyCard(it, BUZZAP_UNITS) } ?: cards[card].energy }
    fun powerWorks() = condition == null
    fun has(effect: Lasting, turn: Int) = effects[effect].let { it != null && turn <= it }
}

data class Side(
    val deck: List<Int>,
    val hand: List<Int> = emptyList(),
    val prizes: List<Int?> = emptyList(),
    val discard: List<Int> = emptyList(),
    val active: InPlay? = null,
    val bench: List<InPlay> = emptyList(),
    val energyTurn: Int? = null,
    val retreatTurn: Int? = null
) {
    fun inPlay() = listOfNotNull(active) + bench
}

sealed interface Step {
    data object CheckHands : Step
    data class DealPrizes(val count: Int) : Step
    data object ChooseFirst : Step
    data class StartTurn(val player: Int) : Step
    data object OpenMenu : Step
    data class Strike(val attack: Int) : Step
    data class Resolve(val attack: Int, val chosen: Option? = null) : Step
    data class Buzz(val electrode: Int, val chosen: PickType? = null) : Step
    data object BetweenTurns : Step
    data object KnockOuts : Step
    data class TakePrize(val player: Int) : Step
    data class Replace(val player: Int) : Step
    data class SuperPotion(val pokemon: Int) : Step
    data object ShuffleTrainers : Step
    data object StripEnergy : Step
    data object SearchDeck : Step
    data class FindTrainer(val finder: Int) : Step
}

@Serializable
data class Result(val winner: Int, val reasons: List<Reason>)

@Serializable
data class Event(
    val n: Int,
    val kind: Happening,
    val player: Int,
    val pokemon: Int? = null,
    val card: String? = null,
    val amount: Int? = null,
    val coins: List<Boolean> = emptyList(),
    val text: String = "",
    val cards: List<String> = emptyList(),
    val onto: Int? = null
)

enum class Happening {
    Mulligan, First, Turn, Draw, Bench, Attach, Evolve, Trainer, Retreat, Active, Attack, Coins, Damage, Heal,
    Inflict, Cure, Shield, Discard, KnockOut, Prize, Retrieve, SuddenDeath, Win,
    Lasting, Bond, Toss, Search, ScoopUp, Trade, Weakness, Resistance, Swap, Return, Buzzap
}

const val EVENTS_KEPT = 30

data class State(
    val sides: List<Side>,
    val turn: Int = 0,
    val player: Int = 0,
    val phase: Phase = Phase.Setup,
    val queue: List<Step> = emptyList(),
    val asks: List<Ask> = emptyList(),
    val result: Result? = null,
    val events: List<Event> = emptyList(),
    val step: Int = 0,
    val nextAsk: Int = 1,
    val nextPokemon: Int = 1,
    val nextEvent: Int = 1
)

interface Engine {
    val cards: List<CardDef>
    val state: State
    fun answer(ask: Int, player: Int, picks: List<String>): Boolean
}
