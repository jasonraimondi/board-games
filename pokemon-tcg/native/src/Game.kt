package pokemon

private const val HAND = 7
private const val PRIZES = 6
private const val BENCH = 5
private const val MULLIGAN_BONUS = 2

interface Chance {
    fun flip(): Boolean
    fun shuffle(cards: List<Int>): List<Int>
}

class Dice(seed: Long) : Chance {
    private val random = java.util.Random(seed)
    override fun flip() = random.nextBoolean()
    override fun shuffle(cards: List<Int>) = cards.shuffled(random)
}

class Game(decks: List<List<CardDef>>, private val chance: Chance, from: State? = null) : Engine {
    override val cards = decks.flatten()
    private val owned = listOf(cards.indices.take(decks[0].size), cards.indices.drop(decks[0].size))
    override var state = from ?: State(List(2) { Side(emptyList()) })
        private set

    init {
        if (from == null) deal(PRIZES)
        run()
    }

    override fun answer(ask: Int, player: Int, picks: List<String>): Boolean {
        val open = state.asks.find { it.id == ask } ?: return false
        if (!open.accepts(player, picks)) return false
        state = state.copy(asks = state.asks - open, step = state.step + 1)
        carryOut(open, picks.map { key -> open.options.first { it.key == key } })
        run()
        return true
    }

    private fun run() {
        while (state.asks.isEmpty() && state.queue.isNotEmpty()) {
            val step = state.queue.first()
            state = state.copy(queue = state.queue.drop(1))
            perform(step)
        }
    }

    private fun perform(step: Step) = when (step) {
        Step.CheckHands -> checkHands()
        is Step.DealPrizes -> for (player in 0..1) change(player) {
            copy(deck = deck.drop(step.count), prizes = deck.take(step.count))
        }
        Step.ChooseFirst -> {
            val first = if (chance.flip()) 0 else 1
            state = state.copy(phase = Phase.Turn)
            happen(Happening.First, first)
            next(Step.StartTurn(first))
        }
        is Step.StartTurn -> startTurn(step.player)
        Step.OpenMenu -> ask(state.player, Kind.Menu, menu())
        is Step.Strike -> strike(step.attack)
        Step.BetweenTurns -> betweenTurns()
        Step.KnockOuts -> knockOuts()
        is Step.TakePrize -> askPrize(step.player)
        is Step.Replace -> askReplacement(step.player)
    }

    private fun carryOut(ask: Ask, picks: List<Option>) {
        val player = ask.player
        when (ask.kind) {
            Kind.Mulligan -> {
                redraw(1 - player)
                ask(player, Kind.Bonus, (0..MULLIGAN_BONUS).map(::PickNumber))
            }
            Kind.Bonus -> draw(player, (picks.single() as PickNumber).n)
            Kind.Active -> {
                val pokemon = enter(player, (picks.single() as PickCard).card)
                change(player) { copy(active = pokemon) }
                val basics = side(player).hand.filter(::isBasic)
                if (basics.isNotEmpty()) ask(player, Kind.Bench, basics.map(::PickCard), 0, BENCH)
            }
            Kind.Bench -> for (pick in picks) bench(player, (pick as PickCard).card)
            Kind.Menu -> act(player, picks.single())
            Kind.Prize -> takePrize(player, (picks.single() as PickPrize).slot)
            Kind.Replace -> {
                val id = (picks.single() as PickPokemon).id
                change(player) { copy(active = bench.first { it.id == id }, bench = bench.filter { it.id != id }) }
                announceActive(player)
            }
            Kind.Lure, Kind.Energy, Kind.Trade, Kind.Retrieve, Kind.Lass -> error("${ask.kind} is never opened")
        }
    }

    private fun deal(prizes: Int) {
        state = state.copy(
            sides = owned.map(::openingSide), turn = 0, phase = Phase.Setup,
            queue = listOf(Step.CheckHands, Step.DealPrizes(prizes), Step.ChooseFirst)
        )
    }

    private fun openingSide(cards: List<Int>) =
        chance.shuffle(cards).let { Side(deck = it.drop(HAND), hand = it.take(HAND)) }

    private fun redraw(player: Int) = change(player) { openingSide(deck + hand) }

    private fun checkHands() {
        val without = (0..1).filter { player -> side(player).hand.none(::isBasic) }
        for (player in without) happen(Happening.Mulligan, player)
        when (without.size) {
            0 -> for (player in 0..1) ask(player, Kind.Active, side(player).hand.filter(::isBasic).map(::PickCard))
            1 -> {
                next(Step.CheckHands)
                val player = without.single()
                ask(1 - player, Kind.Mulligan, listOf(Seen), shown = side(player).hand)
            }
            2 -> {
                next(Step.CheckHands)
                without.forEach(::redraw)
            }
        }
    }

    private fun startTurn(player: Int) {
        state = state.copy(turn = state.turn + 1, player = player)
        happen(Happening.Turn, player, amount = state.turn)
        if (side(player).deck.isEmpty()) return win(1 - player, listOf(Reason.EmptyDeck))
        draw(player, 1)
        next(Step.OpenMenu)
    }

    private fun menu(): List<Option> {
        val side = side(state.player)
        val active = side.active!!
        val energy = active.energy.map { cards[it].type!! }
        val attacks = top(active).attacks.withIndex().filter { (_, attack) -> attack.built && canPay(attack.cost, energy) }
        val payments = waysToPay(top(active).retreat, energy)
        return side.hand.flatMap { plays(side, it) } +
            attacks.map { Attack(it.index) } +
            side.bench.flatMap { target -> payments.map { Retreat(target.id, it) } } +
            EndTurn
    }

    private fun plays(side: Side, card: Int): List<Play> {
        val own = listOfNotNull(side.active) + side.bench
        val def = cards[card]
        return when {
            def.kind == CardKind.Trainer -> emptyList()
            def.kind == CardKind.Energy -> if (side.energyTurn == state.turn) emptyList() else own.map { Play(card, it.id) }
            isBasic(card) -> if (side.bench.size < BENCH) listOf(Play(card)) else emptyList()
            else -> own.filter { canEvolve(it) && top(it).name == def.evolvesFrom }.map { Play(card, it.id) }
        }
    }

    private fun canEvolve(pokemon: InPlay) =
        state.turn > 2 && pokemon.enteredTurn != state.turn && pokemon.evolvedTurn != state.turn

    private fun act(player: Int, action: Option) {
        when (action) {
            is Play -> play(player, action)
            is Retreat -> retreat(player, action)
            is Attack -> return next(Step.Strike(action.index), Step.KnockOuts, *endOfTurn(player))
            EndTurn -> return next(*endOfTurn(player))
            else -> error("${action.key} is not on the menu")
        }
        next(Step.OpenMenu)
    }

    private fun endOfTurn(player: Int) = arrayOf(Step.BetweenTurns, Step.KnockOuts, Step.StartTurn(1 - player))

    private fun play(player: Int, play: Play) {
        val card = play.card
        val number = cards[card].number
        if (play.target == null) {
            happen(Happening.Bench, player, bench(player, card), number)
            return
        }
        change(player) { copy(hand = hand - card) }
        if (cards[card].kind == CardKind.Energy) {
            change(player) { copy(energyTurn = state.turn) }
            change(player, play.target) { copy(energy = energy + card) }
            happen(Happening.Attach, player, play.target, number)
        } else {
            change(player, play.target) { withoutEffects().copy(stack = stack + card, evolvedTurn = state.turn) }
            happen(Happening.Evolve, player, play.target, number)
        }
    }

    private fun retreat(player: Int, retreat: Retreat) {
        val leaving = side(player).active!!
        val paid = retreat.pay.groupingBy { it }.eachCount()
            .flatMap { (type, count) -> leaving.energy.filter { cards[it].type == type }.take(count) }
        happen(Happening.Retreat, player, leaving.id)
        for (card in paid) happen(Happening.Discard, player, leaving.id, cards[card].number)
        val benched = leaving.withoutEffects().copy(energy = leaving.energy - paid.toSet())
        change(player) {
            copy(
                active = bench.first { it.id == retreat.target },
                bench = bench.map { if (it.id == retreat.target) benched else it },
                discard = discard + paid
            )
        }
        announceActive(player)
    }

    private fun strike(index: Int) {
        val attacker = side(state.player).active!!
        val attack = top(attacker).attacks[index]
        val defender = side(1 - state.player).active!!
        happen(Happening.Attack, state.player, attacker.id, text = attack.name)
        hurt(1 - state.player, defender, attackDamage(attack.base, top(attacker), top(defender)), "attack")
    }

    private fun betweenTurns() {
        for (player in 0..1) side(player).active?.takeIf { it.poisoned }?.let { hurt(player, it, POISON_DAMAGE, "poison") }
        val active = side(state.player).active!!
        if (active.condition == Condition.Paralyzed) {
            change(state.player, active.id) { copy(condition = null) }
            happen(Happening.Cure, state.player, active.id, text = Condition.Paralyzed.name)
        }
    }

    private fun hurt(player: Int, pokemon: InPlay, amount: Int, cause: String) {
        change(player, pokemon.id) { copy(damage = damage + amount) }
        happen(Happening.Damage, player, pokemon.id, amount = amount, text = cause)
    }

    private fun knockOuts() {
        val order = listOf(1 - state.player, state.player)
        val losers = order.filter { player -> side(player).active!!.let { it.damage >= top(it).hp } }
        losers.forEach(::discardActive)
        val wins = List(2) { winsAfterKnockOut(it, 1 - it in losers) }
        when {
            wins[0].size != wins[1].size -> {
                val winner = if (wins[0].size > wins[1].size) 0 else 1
                if (Reason.Prizes in wins[winner]) takePrize(winner, side(winner).prizes.indexOfFirst { it != null })
                win(winner, wins[winner])
            }
            wins[0].isNotEmpty() -> {
                happen(Happening.SuddenDeath, state.player)
                deal(1)
            }
            losers.size == 2 -> next(*order.flatMap { listOf(Step.TakePrize(it), Step.Replace(it)) }.toTypedArray())
            losers.size == 1 -> {
                askPrize(1 - losers.single())
                askReplacement(losers.single())
            }
        }
    }

    private fun winsAfterKnockOut(player: Int, takesPrize: Boolean): List<Reason> {
        val other = side(1 - player)
        return listOfNotNull(
            Reason.Prizes.takeIf { takesPrize && side(player).prizes.count { it != null } == 1 },
            Reason.NoPokemon.takeIf { other.active == null && other.bench.isEmpty() }
        )
    }

    private fun discardActive(player: Int) {
        val pokemon = side(player).active!!
        happen(Happening.KnockOut, player, pokemon.id, top(pokemon).number)
        change(player) { copy(active = null, discard = discard + pokemon.energy + pokemon.plusPower + pokemon.stack) }
    }

    private fun askPrize(player: Int) = ask(player, Kind.Prize,
        side(player).prizes.withIndex().filter { it.value != null }.map { PickPrize(it.index) })

    private fun askReplacement(player: Int) = ask(player, Kind.Replace, side(player).bench.map { PickPokemon(it.id) })

    private fun takePrize(player: Int, slot: Int) {
        change(player) {
            copy(hand = hand + prizes[slot]!!, prizes = prizes.mapIndexed { i, card -> card.takeIf { i != slot } })
        }
        happen(Happening.Prize, player, amount = slot)
    }

    private fun win(player: Int, reasons: List<Reason>) {
        happen(Happening.Win, player)
        state = state.copy(phase = Phase.Over, queue = emptyList(), result = Result(player, reasons))
    }

    private fun draw(player: Int, count: Int) {
        if (count == 0) return
        change(player) { copy(deck = deck.drop(count), hand = hand + deck.take(count)) }
        happen(Happening.Draw, player, amount = count)
    }

    private fun bench(player: Int, card: Int): Int {
        val pokemon = enter(player, card)
        change(player) { copy(bench = bench + pokemon) }
        return pokemon.id
    }

    private fun enter(player: Int, card: Int): InPlay {
        val pokemon = InPlay(state.nextPokemon, listOf(card), enteredTurn = state.turn)
        state = state.copy(nextPokemon = state.nextPokemon + 1)
        change(player) { copy(hand = hand - card) }
        return pokemon
    }

    private fun announceActive(player: Int) {
        val active = side(player).active!!
        happen(Happening.Active, player, active.id, top(active).number)
    }

    private fun InPlay.withoutEffects() = copy(condition = null, poisoned = false, shieldUntil = null)
    private fun isBasic(card: Int) = cards[card].kind == CardKind.Pokemon && cards[card].stage == 0
    private fun top(pokemon: InPlay) = cards[pokemon.stack.last()]
    private fun side(player: Int) = state.sides[player]

    private fun change(player: Int, edit: Side.() -> Side) {
        state = state.copy(sides = state.sides.mapIndexed { i, side -> if (i == player) side.edit() else side })
    }

    private fun change(player: Int, pokemon: Int, edit: InPlay.() -> InPlay) {
        fun InPlay.edited() = if (id == pokemon) edit() else this
        change(player) { copy(active = active?.edited(), bench = bench.map { it.edited() }) }
    }

    private fun next(vararg steps: Step) {
        state = state.copy(queue = steps.toList() + state.queue)
    }

    private fun ask(player: Int, kind: Kind, options: List<Option>, min: Int = 1, max: Int = 1, shown: List<Int> = emptyList()) {
        state = state.copy(asks = state.asks + Ask(state.nextAsk, player, kind, options, min, max, shown), nextAsk = state.nextAsk + 1)
    }

    private fun happen(kind: Happening, player: Int, pokemon: Int? = null, card: String? = null, amount: Int? = null, text: String = "") {
        val event = Event(state.nextEvent, kind, player, pokemon, card, amount, text = text)
        state = state.copy(events = (state.events + event).takeLast(EVENTS_KEPT), nextEvent = state.nextEvent + 1)
    }
}
