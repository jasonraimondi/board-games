package pokemon

private const val POTION = 2 * COUNTER
private const val SUPER_POTION = 4 * COUNTER
private const val BILL_CARDS = 2
private const val RETRIEVED_ENERGY = 2

internal fun Game.trainerPlays(player: Int, card: Int): List<Play> {
    val side = side(player)
    val other = side(1 - player)
    fun onto(targets: List<InPlay>) =
        if (targets.isEmpty()) listOf(Play(card, effect = false)) else targets.map { Play(card, it.id) }
    return when (cards[card].name) {
        "Potion" -> side.inPlay().map { Play(card, it.id, effect = it.damage > 0) }
        "Super Potion" -> side.inPlay().filter { it.energy.isNotEmpty() }.map { Play(card, it.id, effect = it.damage > 0) }
        "Energy Removal" -> onto(other.inPlay().filter { it.energy.isNotEmpty() })
        "Gust of Wind" -> onto(other.bench)
        "Switch" -> onto(side.bench)
        "Bill" -> listOf(Play(card, effect = side.deck.isNotEmpty()))
        "Energy Retrieval" -> if (side.hand.size == 1) emptyList() else listOf(Play(card, effect = side.discard.any(::isEnergy)))
        "PlusPower", "Lass" -> listOf(Play(card))
        else -> error("No Trainer named ${cards[card].name}")
    }
}

internal fun Game.playTrainer(player: Int, play: Play) {
    val def = cards[play.card]
    next(Step.OpenMenu)
    happen(Happening.Trainer, player, play.target, def.number)
    if (def.name == "PlusPower") return attachPlusPower(player, play.card)
    change(player) { copy(hand = hand - play.card, discard = discard + play.card) }
    when (def.name) {
        "Potion" -> heal(player, inPlay(player, play.target!!), POTION)
        "Super Potion" -> {
            next(Step.SuperPotion(play.target!!))
            chooseEnergy(player, player, play.target)
        }
        "Energy Removal" -> if (play.target != null) chooseEnergy(player, 1 - player, play.target)
        "Gust of Wind" -> if (play.target != null) switchActive(1 - player, play.target)
        "Switch" -> if (play.target != null) switchActive(player, play.target)
        "Bill" -> draw(player, minOf(BILL_CARDS, side(player).deck.size))
        "Energy Retrieval" -> ask(player, Kind.Trade, side(player).hand.map(::PickCard))
        "Lass" -> {
            next(Step.ShuffleTrainers)
            for (viewer in 0..1) ask(viewer, Kind.Lass, listOf(Seen), shown = side(1 - viewer).hand)
        }
    }
}

internal fun Game.answerTrainer(ask: Ask, picks: List<Option>) {
    val player = ask.player
    when (ask.kind) {
        Kind.Energy -> {
            val (pokemon, type) = picks.single() as PickEnergy
            discardOne((0..1).first { owner -> side(owner).inPlay().any { it.id == pokemon } }, pokemon, type)
        }
        Kind.Trade -> {
            val traded = (picks.single() as PickCard).card
            val offered = side(player).discard.filter(::isEnergy)
            change(player) { copy(hand = hand - traded, discard = discard + traded) }
            if (offered.isNotEmpty()) ask(player, Kind.Retrieve, offered.map(::PickCard), 0, RETRIEVED_ENERGY)
        }
        Kind.Retrieve -> for (pick in picks) {
            val energy = (pick as PickCard).card
            change(player) { copy(hand = hand + energy, discard = discard - energy) }
            happen(Happening.Retrieve, player, card = cards[energy].number)
        }
        Kind.Lass -> Unit
        else -> error("${ask.kind} is not a Trainer's question")
    }
}

internal fun Game.healWithSuperPotion(pokemon: Int) = heal(state.player, inPlay(state.player, pokemon), SUPER_POTION)

internal fun Game.shuffleTrainers() {
    for (player in 0..1) change(player) {
        val (trainers, kept) = hand.partition { cards[it].kind == CardKind.Trainer }
        copy(hand = kept, deck = chance.shuffle(deck + trainers))
    }
}

internal fun Game.discardPlusPower(player: Int) {
    for (pokemon in side(player).inPlay()) for (card in pokemon.plusPower) {
        change(player, pokemon.id) { copy(plusPower = plusPower - card) }
        change(player) { copy(discard = discard + card) }
        happen(Happening.Discard, player, pokemon.id, cards[card].number)
    }
}

private fun Game.attachPlusPower(player: Int, card: Int) {
    val active = side(player).active!!.id
    change(player) { copy(hand = hand - card) }
    change(player, active) { copy(plusPower = plusPower + card) }
    happen(Happening.Attach, player, active, cards[card].number)
}

private fun Game.chooseEnergy(chooser: Int, owner: Int, pokemon: Int) {
    val types = inPlay(owner, pokemon).energy.map { cards[it].type!! }.distinct().sorted()
    if (types.size == 1) discardOne(owner, pokemon, types.single())
    else ask(chooser, Kind.Energy, types.map { PickEnergy(pokemon, it) })
}

private fun Game.discardOne(owner: Int, pokemon: Int, type: Energy) =
    discardEnergy(owner, pokemon, listOf(inPlay(owner, pokemon).energy.first { cards[it].type == type }))

private fun Game.isEnergy(card: Int) = cards[card].kind == CardKind.Energy
private fun Game.inPlay(player: Int, id: Int) = side(player).inPlay().first { it.id == id }
private fun Side.inPlay() = listOfNotNull(active) + bench
