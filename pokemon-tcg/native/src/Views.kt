package pokemon

import kotlinx.serialization.Serializable

@Serializable
data class BoardView(
    val step: Int,
    val players: List<PlayerView>,
    val table: TableView?,
    val asks: List<AskView>,
    val aim: AimView?,
    val events: List<Event>,
    val notice: Notice? = null
)

enum class Notice { OtherVersion, Damaged, Unsaved }

@Serializable
data class PhoneView(
    val player: Int,
    val step: Int,
    val players: List<PlayerView>,
    val table: TableView?,
    val hand: List<HandCard>,
    val ask: AskView?,
    val waiting: Kind?,
    val aim: AimView?,
    val events: List<Event>,
    /** The deck this phone chose for itself. No other view may hold it. */
    val deck: String? = null,
    /** The deck this phone chose for the computer, never one that was drawn. */
    val computerDeck: String? = null
)

@Serializable
data class PlayerView(val name: String, val chosen: Boolean, val joined: Boolean, val present: Boolean)

@Serializable
data class TableView(val phase: Phase, val turn: Int, val player: Int?, val sides: List<SideView>, val result: Result?)

@Serializable
data class SideView(
    val deck: Int,
    val hand: Int,
    val prizes: List<Boolean>,
    val discard: List<String>,
    val active: PokemonView?,
    val bench: List<PokemonView>,
    val energyUsed: Boolean
)

@Serializable
data class PokemonView(
    val id: Int,
    val card: String?,
    val hp: Int = 0,
    val left: Int = 0,
    val damage: Int = 0,
    val energy: Map<String, Int> = emptyMap(),
    val plusPower: Int = 0,
    val condition: Condition? = null,
    val poisoned: Boolean = false,
    val shielded: Boolean = false,
    val defenders: Int = 0,
    val effects: List<String> = emptyList(),
    val usedUp: Boolean = false,
    val under: List<String> = emptyList(),
    val power: String? = null,
    val powerWorks: Boolean = false,
    /** Set only if an attack changed it. */
    val weakness: Energy? = null,
    val resistance: Energy? = null
)

@Serializable
data class HandCard(val id: Int, val card: String)

@Serializable
data class AskView(
    val id: Int,
    val player: Int,
    val kind: Kind,
    val min: Int,
    val max: Int,
    val options: List<OptionView>,
    val shown: List<String>
)

@Serializable
data class OptionView(
    val key: String,
    val from: Int? = null,
    val card: String? = null,
    val pokemon: Int? = null,
    val energy: List<String> = emptyList(),
    val number: Int? = null,
    val effect: Boolean = true,
    val loses: Boolean = false,
    val power: String? = null,
    val giver: Int? = null
)

@Serializable
data class AimView(val id: Int, val player: Int, val from: Int?, val targets: List<Int>)

data class Aim(val id: Int, val player: Int, val ask: Int, val card: Int)

fun Ask.onBoard() = options.filter {
    it is Attack || it is Retreat || it is EndTurn || it is PickPokemon || it is PickEnergy || it is PickEnergies || it is PickPrize || it is PickType || it is Swap || it is Buzz ||
        kind == Kind.Find
}

/** A physical card tells its place in the deck list, and so which deck it is. Board gets the printed number instead. */
fun Ask.boardKey(option: Option, cards: List<CardDef>) =
    if (option is PickCard) "find:${cards[option.card].number}" else option.key

private fun AskView.forBoard(ask: Ask, cards: List<CardDef>) =
    copy(options = ask.onBoard().zip(options) { option, view -> view.copy(key = ask.boardKey(option, cards), from = null) })

private fun Ask.plays(card: Int) = options.filterIsInstance<Play>().filter { it.card == card }
fun Ask.targets(card: Int) = plays(card).mapNotNull { it.target }

fun boardView(players: List<PlayerView>, game: Engine?, aim: Aim?, notice: Notice? = null): BoardView {
    val state = game?.state
    return BoardView(
        step = state?.step ?: 0,
        players = players,
        table = game?.let { tableView(it, null) },
        asks = state?.asks.orEmpty().map { it.view(game!!.cards, it.onBoard(), emptyList()).forBoard(it, game.cards) },
        aim = aim?.view(state!!, private = false),
        events = state?.events.orEmpty(),
        notice = notice
    )
}

fun phoneView(player: Int, players: List<PlayerView>, game: Engine?, aim: Aim?, deck: String? = null, computerDeck: String? = null): PhoneView {
    val state = game?.state
    val ask = state?.asks?.find { it.player == player }
    return PhoneView(
        player = player,
        step = state?.step ?: 0,
        players = players,
        table = game?.let { tableView(it, player) },
        hand = state?.sides?.get(player)?.hand.orEmpty().map { HandCard(it, game!!.cards[it].number) },
        ask = ask?.view(game.cards, ask.options, ask.shown),
        waiting = state?.asks?.find { it.player != player }?.kind,
        aim = aim?.takeIf { it.player == player }?.view(state!!, private = true),
        events = state?.events.orEmpty(),
        deck = deck,
        computerDeck = computerDeck
    )
}

private fun tableView(game: Engine, viewer: Int?): TableView {
    val state = game.state
    val setup = state.phase == Phase.Setup
    return TableView(state.phase, state.turn, state.player.takeUnless { setup }, state.sides.mapIndexed { owner, side ->
        fun show(pokemon: InPlay) =
            if (setup && owner != viewer) PokemonView(pokemon.id, null) else pokemon.view(game.cards, state.turn)
        SideView(
            deck = side.deck.size,
            hand = side.hand.size,
            prizes = side.prizes.map { it != null },
            discard = side.discard.map { game.cards[it].number },
            active = side.active?.let(::show),
            bench = side.bench.map(::show),
            energyUsed = side.energyTurn != null && side.energyTurn == state.turn
        )
    }, state.result)
}

private fun InPlay.view(cards: List<CardDef>, turn: Int): PokemonView {
    val card = cards[stack.last()]
    return PokemonView(id, card.number, card.hp, maxOf(0, card.hp - damage), damage,
        energyCards(cards).sorted().groupingBy { "$it" }.eachCount(), plusPower.size, condition, poisoned,
        shieldUntil != null && turn <= shieldUntil,
        defenders.size, Lasting.values().filter { has(it, turn) }.map { it.label }, usedUp,
        stack.dropLast(1).map { cards[it].number }, card.power?.name, card.power != null && powerWorks(), weakness, resistance)
}

private fun Ask.view(cards: List<CardDef>, offered: List<Option>, shown: List<Int>) = AskView(
    id, player, kind, min, max, offered.map { it.view(cards) }, shown.map { cards[it].number }
)

private fun Option.view(cards: List<CardDef>) = when (this) {
    is Play -> OptionView(key, from = card, card = cards[card].number, pokemon = target, effect = effect, loses = loses, power = power)
    is PickCard -> OptionView(key, from = card, card = cards[card].number)
    is PickPokemon -> OptionView(key, pokemon = id)
    is PickEnergy -> OptionView(key, pokemon = pokemon, energy = listOf("$card"))
    is PickEnergies -> OptionView(key, pokemon = pokemon, energy = this.cards.map { "$it" })
    is Swap -> OptionView(key, pokemon = to, number = amount, power = "Damage Swap", giver = from)
    is Buzz -> OptionView(key, pokemon = to, loses = loses, power = "Buzzap", giver = from)
    is Retreat -> OptionView(key, pokemon = target, energy = pay.map { "$it" })
    is Attack -> OptionView(key, number = index)
    is PickType -> OptionView(key, pokemon = pokemon, energy = listOf("${EnergyCard(type, units)}"))
    is PickPrize -> OptionView(key, number = slot)
    is PickNumber -> OptionView(key, number = n)
    EndTurn, Seen -> OptionView(key)
}

private fun Aim.view(state: State, private: Boolean) = state.asks.first { it.id == ask }.let { menu ->
    AimView(id, player, card.takeIf { private }, menu.targets(card))
}
