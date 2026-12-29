package pokemon

private const val HAND = 7
private const val PRIZES = 6
private const val BENCH = 5
private const val MULLIGAN_BONUS = 2
private const val RAIN_DANCE = "Rain Dance"
private const val STRIKES_BACK = "Strikes Back"
private const val DAMAGE_SWAP = "Damage Swap"
private const val BUZZAP = "Buzzap"
private const val STRIKE_BACK_DAMAGE = 10
private val TYPES = Energy.values().toList() - Energy.Colorless
private val CONFUSED = Condition.Confused.name
private val ASLEEP = Condition.Asleep.name

interface Chance {
    fun flip(): Boolean
    fun shuffle(cards: List<Int>): List<Int>
}

class Dice(seed: Long) : Chance {
    private val random = java.util.Random(seed)
    override fun flip() = random.nextBoolean()
    override fun shuffle(cards: List<Int>) = cards.shuffled(random)
}

class Game(decks: List<List<CardDef>>, internal val chance: Chance, from: State? = null) : Engine {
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
        is Step.Resolve -> resolve(step)
        is Step.Buzz -> buzz(step.electrode, step.chosen!!)
        Step.BetweenTurns -> betweenTurns()
        Step.KnockOuts -> knockOuts()
        is Step.TakePrize -> askPrize(step.player)
        is Step.Replace -> askReplacement(step.player)
        is Step.SuperPotion -> healWithSuperPotion(step.pokemon)
        Step.ShuffleTrainers -> shuffleTrainers()
        Step.StripEnergy -> stripEnergy()
        Step.SearchDeck -> searchDeck()
        is Step.FindTrainer -> findTrainer(step.finder)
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
                // Asked even without another Basic, because the others would learn that from a missing question.
                ask(player, Kind.Bench, side(player).hand.filter(::isBasic).map(::PickCard), 0, BENCH)
            }
            Kind.Bench -> for (pick in picks) bench(player, (pick as PickCard).card)
            Kind.Menu -> act(player, picks.single())
            Kind.Prize -> takePrize(player, (picks.single() as PickPrize).slot)
            Kind.Replace -> {
                val id = (picks.single() as PickPokemon).id
                change(player) { copy(active = bench.first { it.id == id }, bench = bench.filter { it.id != id }) }
                announceActive(player)
            }
            Kind.Lure, Kind.Weakness, Kind.Resistance -> {
                val waiting = state.queue.first() as Step.Resolve
                state = state.copy(queue = state.queue.drop(1))
                next(waiting.copy(chosen = picks.single()))
            }
            Kind.Buzzap -> {
                val waiting = state.queue.first() as Step.Buzz
                state = state.copy(queue = state.queue.drop(1))
                next(waiting.copy(chosen = picks.single() as PickType))
            }
            Kind.Energy, Kind.Trade, Kind.Retrieve, Kind.Lass, Kind.Discard, Kind.Search, Kind.Target, Kind.Strip, Kind.Find,
            Kind.Offer, Kind.Fetch, Kind.Return -> answerTrainer(ask, picks)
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
        val energy = active.energyCards(cards)
        val held = active.condition == Condition.Paralyzed || active.condition == Condition.Asleep
        val attacks = top(active).attacks.withIndex()
            .filter { (_, attack) -> !held && attack.built && canPay(attack.cost, energy) && allowed(active, attack) }
        val payments = if (held || active.failedRetreatTurn == state.turn) emptySet()
            else waysToPay(top(active).retreat, energy)
        return side.hand.flatMap { plays(side, it) } +
            attacks.map { Attack(it.index) } +
            side.bench.flatMap { target -> payments.map { Retreat(target.id, it) } } +
            swaps(side) +
            side.inPlay().filter { it.uses(BUZZAP) }.flatMap { electrode -> (side.inPlay() - electrode).map { Buzz(electrode.id, it.id, prizesLeft(1 - state.player) == 1) } } +
            EndTurn
    }

    /** For each two Pokémon one counter, or as many as possible at once. */
    private fun swaps(side: Side): List<Swap> {
        val own = side.inPlay()
        if (own.none { it.uses(DAMAGE_SWAP) }) return emptyList()
        return own.flatMap { giver -> (own - giver).flatMap { taker ->
            val most = minOf(giver.damage, top(taker).hp - taker.damage - COUNTER)
            if (most <= 0) emptyList() else setOf(COUNTER, most).map { Swap(giver.id, taker.id, it) }
        } }
    }

    private fun allowed(active: InPlay, attack: AttackInfo) = rules(active, attack).let { rules ->
        !(rules.once && active.usedUp) &&
            !(rules.onlyAsleep && side(1 - state.player).active!!.condition != Condition.Asleep)
    }

    private fun plays(side: Side, card: Int): List<Play> {
        val own = side.inPlay()
        val def = cards[card]
        return when {
            def.kind == CardKind.Trainer -> trainerPlays(state.player, card)
            def.kind == CardKind.Energy -> own.mapNotNull { target ->
                val power = RAIN_DANCE.takeIf { rainDances(side, card, target) }
                if (power == null && side.energyTurn == state.turn) null else Play(card, target.id, power = power)
            }
            isBasic(card) -> if (side.bench.size < BENCH) listOf(Play(card)) else emptyList()
            else -> own.filter { canEvolve(it) && top(it).name == def.evolvesFrom }.map { Play(card, it.id) }
        }
    }

    /** A Pokémon Power works from the Bench too. */
    private fun rainDances(side: Side, card: Int, target: InPlay) = cards[card].type == Energy.Water && top(target).type == Energy.Water &&
        side.inPlay().any { it.uses(RAIN_DANCE) }

    private fun InPlay.uses(power: String) = top(this).power?.name == power && powerWorks()

    internal fun canEvolve(pokemon: InPlay) =
        state.turn > 2 && pokemon.enteredTurn != state.turn && pokemon.evolvedTurn != state.turn

    private fun act(player: Int, action: Option) {
        when (action) {
            is Play -> if (cards[action.card].kind == CardKind.Trainer) return playTrainer(player, action) else play(player, action)
            is Retreat -> retreat(player, action)
            is Swap -> swap(player, action)
            is Buzz -> {
                next(Step.Buzz(action.from), Step.OpenMenu)
                return ask(player, Kind.Buzzap, TYPES.map { PickType(it, action.to, BUZZAP_UNITS) })
            }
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
        if (cards[card].kind != CardKind.Energy) return evolve(player, play.target, card)
        change(player) { copy(hand = hand - card, energyTurn = if (play.power == null) state.turn else energyTurn) }
        change(player, play.target) { copy(energy = energy + card) }
        happen(Happening.Attach, player, play.target, number, text = play.power.orEmpty())
    }

    internal fun evolve(player: Int, pokemon: Int, card: Int) {
        change(player) { copy(hand = hand - card) }
        change(player, pokemon) { withoutEffects().copy(stack = stack + card, evolvedTurn = state.turn, failedRetreatTurn = null) }
        happen(Happening.Evolve, player, pokemon, cards[card].number)
    }

    private fun swap(player: Int, swap: Swap) {
        change(player, swap.from) { copy(damage = damage - swap.amount) }
        change(player, swap.to) { copy(damage = damage + swap.amount, swapTurn = state.turn) }
        happen(Happening.Swap, player, swap.from, amount = swap.amount, onto = swap.to)
    }

    private fun buzz(id: Int, chosen: PickType) {
        val player = state.player
        val electrode = side(player).inPlay().first { it.id == id }
        val card = electrode.stack.last()
        happen(Happening.Buzzap, player, id, cards[card].number, text = "${EnergyCard(chosen.type, chosen.units)}", onto = chosen.pokemon)
        takeOutOfPlay(player, electrode, electrode.stack - card)
        change(player, chosen.pokemon) { copy(energy = energy + card, buzzed = buzzed + (card to chosen.type)) }
        settle(List(2) { if (it == player) 1 else 0 })
    }

    private fun retreat(player: Int, retreat: Retreat) {
        val leaving = side(player).active!!
        change(player) { copy(retreatTurn = state.turn) }
        happen(Happening.Retreat, player, leaving.id)
        discardEnergy(player, leaving.id, cardsOf(leaving, retreat.pay))
        if (leaving.condition == Condition.Confused && flip(1, CONFUSED) == 0)
            return change(player, leaving.id) { copy(failedRetreatTurn = state.turn) }
        switchActive(player, retreat.target)
    }

    internal fun cardsOf(pokemon: InPlay, chosen: List<EnergyCard>) = chosen.groupingBy { it }.eachCount()
        .flatMap { (kind, count) -> pokemon.energy.zip(pokemon.energyCards(cards)).filter { it.second == kind }.take(count).map { it.first } }

    internal fun discardEnergy(player: Int, pokemon: Int, paid: List<Int>) {
        val holder = side(player).inPlay().first { it.id == pokemon }
        for (card in paid) happen(Happening.Discard, player, pokemon, cards[card].number,
            text = if (card in holder.buzzed) "${EnergyCard(holder.buzzed.getValue(card), BUZZAP_UNITS)}" else "")
        change(player, pokemon) { copy(energy = energy - paid.toSet(), buzzed = buzzed - paid.toSet()) }
        change(player) { copy(discard = discard + paid) }
    }

    internal fun switchActive(player: Int, target: Int) {
        val benched = side(player).active!!.withoutEffects()
        change(player) {
            copy(active = bench.first { it.id == target }, bench = bench.map { if (it.id == target) benched else it })
        }
        announceActive(player)
    }

    private fun flip(count: Int, text: String, player: Int = state.player): Int {
        val coins = List(count) { chance.flip() }
        happen(Happening.Coins, player, text = text, coins = coins)
        return coins.count { it }
    }

    private fun strike(index: Int) {
        val attacker = side(state.player).active!!
        val attack = top(attacker).attacks[index]
        happen(Happening.Attack, state.player, attacker.id, text = attack.name)
        next(Step.Resolve(index))
        val targets = side(1 - state.player).bench.map { PickPokemon(it.id) }
        val defender = side(1 - state.player).active!!
        val blocked = defender.has(Lasting.Barrier, state.turn)
        fun askType(kind: Kind, pokemon: InPlay) = ask(state.player, kind, TYPES.map { PickType(it, pokemon.id) })
        for (effect in rules(attacker, attack).effects) when (effect) {
            Effect.Lure -> if (!blocked && targets.isNotEmpty()) ask(state.player, Kind.Lure, targets)
            Effect.ChangeWeakness -> if (!blocked && top(defender).weakness != null) askType(Kind.Weakness, defender)
            Effect.ChangeResistance -> askType(Kind.Resistance, attacker)
            else -> Unit
        }
    }

    private fun rules(attacker: InPlay, attack: AttackInfo) = ATTACKS[top(attacker).number to attack.name] ?: AttackDef()

    private fun resolve(step: Step.Resolve) {
        val attacker = side(state.player).active!!
        val attack = top(attacker).attacks[step.attack]
        val rules = rules(attacker, attack)
        rules.discard?.let { type ->
            discardEnergy(state.player, attacker.id, cardsOf(attacker, attacker.energyCards(cards).filter { it.type == type }.take(1)))
        }
        if (rules.discardAll) discardEnergy(state.player, attacker.id, attacker.energy)
        fun useUp() { if (rules.once) change(state.player, attacker.id) { copy(usedUp = true) } }
        if (attacker.has(Lasting.SandAttack, state.turn) && flip(1, Lasting.SandAttack.label) == 0) return useUp()
        if (attacker.condition == Condition.Confused && flip(1, CONFUSED) == 0) return hurtSelf(CONFUSION_DAMAGE)
        useUp()
        val defender = side(1 - state.player).active!!
        var recoil = 0
        val base = when (val damage = rules.damage) {
            Damage.Printed -> attack.base
            is Damage.PerHeads -> attack.base * flip(damage.coins, attack.name)
            Damage.PerOwnCounter -> attack.base * (attacker.damage / COUNTER)
            Damage.LessPerOwnCounter -> maxOf(0, attack.base - attacker.damage)
            Damage.MorePerCounter -> attack.base + defender.damage
            Damage.MorePerEnergy -> attack.base + DAMAGE_PER_ENERGY * defender.energy.size
            Damage.HalfOfWhatIsLeft -> halfOf(top(defender).hp - defender.damage)
            is Damage.MorePerSpareEnergy -> attack.base + spareDamage(damage, attack.cost, attacker.energyCards(cards))
            is Damage.MoreOrHurtSelf ->
                if (flip(1, attack.name) == 1) attack.base + damage.amount else attack.base.also { recoil = damage.amount }
        }
        val shielded = defender.shieldUntil != null && state.turn <= defender.shieldUntil || defender.has(Lasting.Barrier, state.turn)
        val dealt = attackDamage(base, top(attacker), top(defender).asIn(defender), attacker.plusPower.size, defender.defenders.size,
            shielded, defender.has(Lasting.Harden, state.turn))
        hurtByAttack(1 - state.player, defender, dealt)
        if (recoil > 0) hurtSelf(recoil)
        for (effect in rules.effects) apply(effect, attack.name, dealt, step.chosen)
        if (defender.has(Lasting.DestinyBond, state.turn) && defender.damage + dealt >= top(defender).hp) {
            change(state.player, attacker.id) { copy(doomed = true) }
            happen(Happening.Bond, state.player, attacker.id)
        }
    }

    private fun apply(effect: Effect, attack: String, dealt: Int, chosen: Option?) {
        val player = state.player
        val attacker = side(player).active!!
        val defender = side(1 - player).active!!
        val barred = defender.has(Lasting.Barrier, state.turn)
        when (effect) {
            is Effect.OnHeads -> if (flip(1, attack) == 1) apply(effect.effect, attack, dealt, chosen)
            is Effect.OnTails -> if (flip(1, attack) == 0) apply(effect.effect, attack, dealt, chosen)
            is Effect.EitherWay -> apply(if (flip(1, attack) == 1) effect.heads else effect.tails, attack, dealt, chosen)
            is Effect.Inflict -> if (!barred) {
                change(1 - player, defender.id) { copy(condition = effect.condition) }
                happen(Happening.Inflict, 1 - player, defender.id, text = effect.condition.name)
            }
            Effect.Poison -> if (!barred) {
                change(1 - player, defender.id) { copy(poisoned = true) }
                happen(Happening.Inflict, 1 - player, defender.id, text = "Poisoned")
            }
            is Effect.HurtSelf -> hurtSelf(effect.amount)
            Effect.Leech -> if (dealt > 0) heal(player, attacker, COUNTER)
            Effect.Recover -> heal(player, attacker, attacker.damage)
            Effect.Shield -> {
                change(player, attacker.id) { copy(shieldUntil = state.turn + 1) }
                happen(Happening.Shield, player, attacker.id)
            }
            Effect.Lure -> if (chosen != null) switchActive(1 - player, (chosen as PickPokemon).id)
            Effect.ChangeWeakness -> if (chosen != null) {
                val type = (chosen as PickType).type
                change(1 - player, defender.id) { copy(weakness = type) }
                happen(Happening.Weakness, 1 - player, defender.id, text = type.name)
            }
            Effect.ChangeResistance -> {
                val type = (chosen as PickType).type
                change(player, attacker.id) { copy(resistance = type) }
                happen(Happening.Resistance, player, attacker.id, text = type.name)
            }
            is Effect.Last -> last(player, attacker, effect.by)
            Effect.SandAttack -> if (!barred) last(1 - player, defender, Lasting.SandAttack)
            is Effect.HurtBenches -> for (owner in listOf(1 - player, player)) for (pokemon in side(owner).bench)
                hurtByAttack(owner, pokemon, reduced(effect.amount, pokemon.defenders.size))
        }
    }

    /** [pokemon] as it was before the attack, because Strikes Back works against the attack that puts Machamp to sleep. */
    private fun hurtByAttack(owner: Int, pokemon: InPlay, amount: Int) {
        hurt(owner, pokemon, amount, "attack")
        if (amount > 0 && owner != state.player && pokemon.uses(STRIKES_BACK))
            hurt(state.player, side(state.player).active!!, STRIKE_BACK_DAMAGE, STRIKES_BACK)
    }

    private fun last(player: Int, pokemon: InPlay, effect: Lasting) {
        change(player, pokemon.id) { copy(effects = effects + (effect to state.turn + 1)) }
        happen(Happening.Lasting, player, pokemon.id, text = effect.label)
    }

    private fun hurtSelf(amount: Int) {
        val attacker = side(state.player).active!!
        hurt(state.player, attacker, attackDamage(amount, top(attacker), top(attacker).asIn(attacker), defenders = attacker.defenders.size), "self")
    }

    internal fun heal(player: Int, pokemon: InPlay, most: Int) {
        val amount = minOf(most, pokemon.damage)
        if (amount == 0) return
        change(player, pokemon.id) { copy(damage = damage - amount) }
        happen(Happening.Heal, player, pokemon.id, amount = amount)
    }

    private fun betweenTurns() {
        discardPlusPower(state.player)
        discardDefenders(1 - state.player)
        for (player in 0..1) side(player).active?.takeIf { it.poisoned }?.let { hurt(player, it, POISON_DAMAGE, "poison") }
        for (player in 0..1) side(player).active!!.takeIf { it.condition == Condition.Asleep && !fallen(it) }?.let {
            if (flip(1, ASLEEP, player) == 1) cure(player, it)
        }
        side(state.player).active!!.takeIf { it.condition == Condition.Paralyzed }?.let { cure(state.player, it) }
    }

    private fun cure(player: Int, pokemon: InPlay) {
        change(player, pokemon.id) { copy(condition = null) }
        happen(Happening.Cure, player, pokemon.id, text = pokemon.condition!!.name)
    }

    private fun hurt(player: Int, pokemon: InPlay, amount: Int, cause: String) {
        if (amount == 0) return
        change(player, pokemon.id) { copy(damage = damage + amount) }
        happen(Happening.Damage, player, pokemon.id, amount = amount, text = cause)
    }

    private fun knockOuts() {
        val order = listOf(1 - state.player, state.player)
        val fallen = List(2) { side(it).inPlay().filter(::fallen) }
        for (player in order) for (pokemon in fallen[player]) discard(player, pokemon)
        settle(fallen.map { it.size })
    }

    /** Prizes, new Active Pokémon or the end of the match after each player lost [fallen] Pokémon. */
    private fun settle(fallen: List<Int>) {
        val order = listOf(1 - state.player, state.player)
        val due = List(2) { player -> minOf(fallen[1 - player], prizesLeft(player)) }
        val wins = List(2) { winsAfterKnockOut(it, due[it]) }
        when {
            wins[0].size != wins[1].size -> {
                val winner = if (wins[0].size > wins[1].size) 0 else 1
                if (Reason.Prizes in wins[winner]) repeat(due[winner]) { takePrize(winner, side(winner).prizes.indexOfFirst { it != null }) }
                win(winner, wins[winner])
            }
            wins[0].isNotEmpty() -> {
                happen(Happening.SuddenDeath, state.player)
                deal(1)
            }
            fallen.any { it == 0 } && state.sides.any { it.active == null } -> {
                val loser = state.sides.indexOfFirst { it.active == null }
                askPrize(1 - loser)
                askReplacement(loser)
                next(*Array(due[1 - loser] - 1) { Step.TakePrize(1 - loser) })
            }
            else -> next(*order.flatMap { player ->
                List(due[player]) { Step.TakePrize(player) } + listOfNotNull(Step.Replace(player).takeIf { side(player).active == null })
            }.toTypedArray())
        }
    }

    private fun winsAfterKnockOut(player: Int, due: Int): List<Reason> {
        val other = side(1 - player)
        return listOfNotNull(
            Reason.Prizes.takeIf { due > 0 && prizesLeft(player) == due },
            Reason.NoPokemon.takeIf { other.active == null && other.bench.isEmpty() }
        )
    }

    private fun fallen(pokemon: InPlay) = pokemon.doomed || pokemon.damage >= top(pokemon).hp

    private fun discard(player: Int, pokemon: InPlay) {
        happen(Happening.KnockOut, player, pokemon.id, top(pokemon).number)
        takeOutOfPlay(player, pokemon, pokemon.stack)
    }

    private fun takeOutOfPlay(player: Int, pokemon: InPlay, discarded: List<Int>) = change(player) {
        copy(active = active.takeIf { it != pokemon }, bench = bench - pokemon,
            discard = discard + pokemon.energy + pokemon.plusPower + pokemon.defenders + discarded)
    }

    internal fun scoopUp(player: Int, pokemon: InPlay) {
        val basic = pokemon.stack.first()
        happen(Happening.ScoopUp, player, pokemon.id, cards[basic].number)
        takeOutOfPlay(player, pokemon, pokemon.stack - basic)
        change(player) { copy(hand = hand + basic) }
        if (side(player).inPlay().isEmpty()) win(1 - player, listOf(Reason.NoPokemon))
        else if (side(player).active == null) next(Step.Replace(player))
    }

    private fun prizesLeft(player: Int) = side(player).prizes.count { it != null }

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

    internal fun draw(player: Int, count: Int) {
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

    internal fun announceActive(player: Int) {
        val active = side(player).active!!
        happen(Happening.Active, player, active.id, top(active).number)
    }

    internal fun InPlay.withoutEffects() = copy(condition = null, poisoned = false, shieldUntil = null, effects = emptyMap(),
        weakness = null, resistance = null)
    private fun isBasic(card: Int) = cards[card].kind == CardKind.Pokemon && cards[card].stage == 0
    internal fun top(pokemon: InPlay) = cards[pokemon.stack.last()]
    internal fun side(player: Int) = state.sides[player]

    internal fun change(player: Int, edit: Side.() -> Side) {
        state = state.copy(sides = state.sides.mapIndexed { i, side -> if (i == player) side.edit() else side })
    }

    internal fun change(player: Int, pokemon: Int, edit: InPlay.() -> InPlay) {
        fun InPlay.edited() = if (id == pokemon) edit() else this
        change(player) { copy(active = active?.edited(), bench = bench.map { it.edited() }) }
    }

    internal fun next(vararg steps: Step) {
        state = state.copy(queue = steps.toList() + state.queue)
    }

    internal fun ask(player: Int, kind: Kind, options: List<Option>, min: Int = 1, max: Int = 1, shown: List<Int> = emptyList()) {
        state = state.copy(asks = state.asks + Ask(state.nextAsk, player, kind, options, min, max, shown), nextAsk = state.nextAsk + 1)
    }

    internal fun happen(kind: Happening, player: Int, pokemon: Int? = null, card: String? = null, amount: Int? = null, text: String = "",
                        coins: List<Boolean> = emptyList(), cards: List<String> = emptyList(), onto: Int? = null) {
        val event = Event(state.nextEvent, kind, player, pokemon, card, amount, coins, text, cards, onto)
        state = state.copy(events = (state.events + event).takeLast(EVENTS_KEPT), nextEvent = state.nextEvent + 1)
    }
}
