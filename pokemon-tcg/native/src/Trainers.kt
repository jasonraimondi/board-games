package pokemon

private const val POTION = 2 * COUNTER
private const val SUPER_POTION = 4 * COUNTER
private const val BILL_CARDS = 2
private const val RETRIEVED_ENERGY = 2
private const val SEARCH_COST = 2
private const val OAK_CARDS = 7
private const val RETURNED_CARDS = 2
private const val STRIPPED_ENERGY = 2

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
        "Energy Retrieval" -> if (side.hand.size == 1) emptyList() else listOf(Play(card, effect = side.discard.any(::isBasicEnergy)))
        "Defender" -> side.inPlay().map { Play(card, it.id) }
        "Computer Search" -> if (side.hand.size <= SEARCH_COST) emptyList() else listOf(Play(card, effect = side.deck.isNotEmpty()))
        "Item Finder" -> if (side.hand.size <= SEARCH_COST || side.discard.none(::isTrainer)) emptyList() else listOf(Play(card))
        "Scoop Up" -> side.inPlay().map { Play(card, it.id, loses = side.bench.isEmpty()) }
        "Professor Oak" -> listOf(Play(card, effect = side.hand.size > 1 || side.deck.isNotEmpty()))
        "Super Energy Removal" -> side.inPlay().filter { it.energy.isNotEmpty() }
            .map { Play(card, it.id, effect = other.inPlay().any { opposing -> opposing.energy.isNotEmpty() }) }
        "Pokémon Breeder" -> side.inPlay().filter { stage2For(side, it) != null }.map { Play(card, it.id) }
        "Pokémon Trader" -> if (side.hand.none(::isPokemon)) emptyList() else listOf(Play(card, effect = side.deck.isNotEmpty()))
        "Maintenance" -> if (side.hand.size <= RETURNED_CARDS) emptyList() else listOf(Play(card))
        "Full Heal" -> listOf(Play(card, effect = side.active!!.condition != null || side.active.poisoned))
        "Pokémon Center" -> listOf(Play(card, effect = side.inPlay().any { it.damage > 0 }))
        "PlusPower", "Lass" -> listOf(Play(card))
        else -> error("No Trainer named ${cards[card].name}")
    }
}

internal fun Game.playTrainer(player: Int, play: Play) {
    val def = cards[play.card]
    next(Step.OpenMenu)
    happen(Happening.Trainer, player, play.target, def.number)
    if (def.name == "PlusPower") return attach(player, side(player).active!!.id, play.card) { copy(plusPower = plusPower + play.card) }
    if (def.name == "Defender") return attach(player, play.target!!, play.card) { copy(defenders = defenders + play.card) }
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
        "Computer Search", "Item Finder" -> {
            next(if (def.name == "Item Finder") Step.FindTrainer(play.card) else Step.SearchDeck)
            ask(player, Kind.Discard, side(player).hand.map(::PickCard), SEARCH_COST, SEARCH_COST)
        }
        "Maintenance" -> ask(player, Kind.Return, side(player).hand.map(::PickCard), RETURNED_CARDS, RETURNED_CARDS)
        "Full Heal" -> {
            val active = side(player).active!!
            change(player, active.id) { copy(condition = null, poisoned = false) }
            for (cured in listOfNotNull(active.condition?.name, "Poisoned".takeIf { active.poisoned })) happen(Happening.Cure, player, active.id, text = cured)
        }
        "Pokémon Center" -> for (hurt in side(player).inPlay().filter { it.damage > 0 }) {
            heal(player, hurt, hurt.damage)
            discardEnergy(player, hurt.id, hurt.energy)
        }
        "Scoop Up" -> scoopUp(player, inPlay(player, play.target!!))
        "Pokémon Breeder" -> evolve(player, play.target!!, stage2For(side(player), inPlay(player, play.target))!!)
        "Pokémon Trader" -> if (play.effect) ask(player, Kind.Offer, side(player).hand.filter(::isPokemon).map(::PickCard))
        "Professor Oak" -> {
            toss(player, side(player).hand)
            draw(player, minOf(OAK_CARDS, side(player).deck.size))
        }
        "Super Energy Removal" -> {
            next(Step.StripEnergy)
            chooseEnergy(player, player, play.target!!)
        }
    }
}

internal fun Game.answerTrainer(ask: Ask, picks: List<Option>) {
    val player = ask.player
    when (ask.kind) {
        Kind.Energy -> {
            val (pokemon, card) = picks.single() as PickEnergy
            discardOne((0..1).first { owner -> side(owner).inPlay().any { it.id == pokemon } }, pokemon, card)
        }
        Kind.Trade -> {
            val traded = (picks.single() as PickCard).card
            val offered = side(player).discard.filter(::isBasicEnergy)
            change(player) { copy(hand = hand - traded, discard = discard + traded) }
            if (offered.isNotEmpty()) ask(player, Kind.Retrieve, offered.map(::PickCard), 0, RETRIEVED_ENERGY)
        }
        Kind.Retrieve, Kind.Find -> for (pick in picks) {
            val card = (pick as PickCard).card
            change(player) { copy(hand = hand + card, discard = discard - card) }
            happen(Happening.Retrieve, player, card = cards[card].number)
        }
        Kind.Lass -> Unit
        Kind.Discard -> toss(player, picks.map { (it as PickCard).card })
        Kind.Return -> {
            val returned = picks.map { (it as PickCard).card }
            change(player) { copy(hand = hand - returned.toSet(), deck = chance.shuffle(deck + returned)) }
            happen(Happening.Return, player, amount = returned.size)
            draw(player, 1)
        }
        Kind.Search -> {
            val found = (picks.single() as PickCard).card
            change(player) { copy(hand = hand + found, deck = chance.shuffle(deck - found)) }
            happen(Happening.Search, player)
        }
        Kind.Offer -> {
            val offered = (picks.single() as PickCard).card
            val found = side(player).deck.filter(::isPokemon).sorted()
            ask(player, Kind.Fetch, found.map(::PickCard).ifEmpty { listOf(Seen) }, shown = listOf(offered))
        }
        Kind.Fetch -> {
            val offered = ask.shown.single()
            val fetched = (picks.single() as? PickCard)?.card
            if (fetched == null) return change(player) { copy(deck = chance.shuffle(deck)) }
            change(player) { copy(hand = hand - offered + fetched, deck = chance.shuffle(deck - fetched + offered)) }
            happen(Happening.Trade, player, cards = listOf(offered, fetched).map { cards[it].number })
        }
        Kind.Target -> askStripped(player, (picks.single() as PickPokemon).id)
        Kind.Strip -> {
            val (pokemon, chosen) = picks.single() as PickEnergies
            discardEnergy(1 - player, pokemon, cardsOf(inPlay(1 - player, pokemon), chosen))
        }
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

internal fun Game.searchDeck() {
    // Sorted, because the order of the options would show the order of the deck.
    val deck = side(state.player).deck.sorted()
    if (deck.isNotEmpty()) ask(state.player, Kind.Search, deck.map(::PickCard))
}

internal fun Game.findTrainer(finder: Int) {
    val found = (side(state.player).discard - finder).filter(::isTrainer).distinctBy { cards[it].number }
    ask(state.player, Kind.Find, found.map(::PickCard))
}

internal fun Game.stripEnergy() {
    val player = state.player
    val targets = side(1 - player).inPlay().filter { it.energy.isNotEmpty() }
    if (targets.size == 1) askStripped(player, targets.single().id)
    else if (targets.isNotEmpty()) ask(player, Kind.Target, targets.map { PickPokemon(it.id) })
}

private fun Game.askStripped(player: Int, pokemon: Int) {
    val attached = inPlay(1 - player, pokemon).energyCards(cards)
    val ways = (0..minOf(STRIPPED_ENERGY, attached.size)).flatMap { count -> waysToPay(count, attached) { 1 } }
    ask(player, Kind.Strip, ways.map { PickEnergies(pokemon, it) })
}

private fun Game.toss(player: Int, tossed: List<Int>) {
    if (tossed.isEmpty()) return
    change(player) { copy(hand = hand - tossed.toSet(), discard = discard + tossed) }
    happen(Happening.Toss, player, cards = tossed.map { cards[it].number })
}

internal fun Game.discardPlusPower(player: Int) = discardAttached(player) { plusPower }
internal fun Game.discardDefenders(player: Int) = discardAttached(player) { defenders }

private fun Game.discardAttached(player: Int, attached: InPlay.() -> List<Int>) {
    for (pokemon in side(player).inPlay()) for (card in pokemon.attached()) {
        change(player, pokemon.id) { copy(plusPower = plusPower - card, defenders = defenders - card) }
        change(player) { copy(discard = discard + card) }
        happen(Happening.Discard, player, pokemon.id, cards[card].number)
    }
}

private fun Game.attach(player: Int, pokemon: Int, card: Int, edit: InPlay.() -> InPlay) {
    change(player) { copy(hand = hand - card) }
    change(player, pokemon, edit)
    happen(Happening.Attach, player, pokemon, cards[card].number)
}

private fun Game.chooseEnergy(chooser: Int, owner: Int, pokemon: Int) {
    val kinds = inPlay(owner, pokemon).energyCards(cards).distinct().sorted()
    if (kinds.size == 1) discardOne(owner, pokemon, kinds.single())
    else ask(chooser, Kind.Energy, kinds.map { PickEnergy(pokemon, it) })
}

private fun Game.discardOne(owner: Int, pokemon: Int, card: EnergyCard) =
    discardEnergy(owner, pokemon, cardsOf(inPlay(owner, pokemon), listOf(card)))

/** No Basic of this set leads to two different Stage 2 Pokémon, so the target decides the card. */
private fun Game.stage2For(side: Side, pokemon: InPlay) = side.hand.firstOrNull {
    cards[it].stage == 2 && pokemon.stack.size == 1 && canEvolve(pokemon) && cards[it].basic == top(pokemon).name
}

private fun Game.isPokemon(card: Int) = cards[card].kind == CardKind.Pokemon
private fun Game.isBasicEnergy(card: Int) = cards[card].isBasicEnergy
private fun Game.isTrainer(card: Int) = cards[card].kind == CardKind.Trainer
private fun Game.inPlay(player: Int, id: Int) = side(player).inPlay().first { it.id == id }
