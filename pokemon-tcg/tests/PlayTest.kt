package pokemon

import java.io.File
import java.util.concurrent.CompletableFuture
import kotlinx.serialization.decodeFromString
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

private const val FAMOUS_SEED = 30936L
private const val MAGAZINE_SEED = 27563L
private const val SWAP_SEED = 13800L

/** Whole matches on the real rules, server, phone page and Board table together. */
class PlayTest : Phones() {
    private val a = "ash-" + nonce().take(6)
    private val b = "misty-" + nonce().take(6)
    private val phones = listOf(a, b)
    private val games = mutableListOf<Game>()
    private lateinit var server: TableServer
    private lateinit var table: LiveTable

    private val state get() = synchronized(server) { games.last().state }
    private fun board() = json.decodeFromString<BoardView>(server.board())
    private fun active(player: Int) = board().table!!.sides[player].active!!
    private fun askOf(player: Int) = board().asks.first { it.player == player }.id
    private fun pokemon(player: Int, name: String) = state.sides[player].let { listOfNotNull(it.active) + it.bench }
        .first { cards[it.stack.last()].name == name }.id
    private val cards get() = synchronized(server) { games.last().cards }

    private fun answerOnBoard(player: Int, key: String) = table.tap("answer ${askOf(player)} $key")
    private fun aimOnBoard(pokemon: Int) = table.tap("target ${board().aim!!.id} $pokemon")
    private fun together(vararg taps: () -> Unit) = taps.map { CompletableFuture.runAsync(it) }.forEach { it.join() }

    private fun tapTarget(session: String, place: String) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "[...document.querySelectorAll('.targets button')].find(one => one.textContent.includes('$place')).dataset.target = 1")
        browser(session, "click", "[data-target]")
    }

    private fun aim(session: String, card: String) {
        tapCard(session, card)
        val powers = state.asks.single().options.filterIsInstance<Play>().filter { cards[it.card].name == card }.map { it.power }
        says(session, "status", if (card == "Super Energy Removal") "Tap your Pokémon that pays 1 Energy, on Board or here"
            else if (powers.all { it == "Rain Dance" }) "Rain Dance: tap a glowing Pokémon, on Board or here"
            else if ("Rain Dance" in powers) "Rain Dance on Water Pokémon. Others use your 1 Energy"
            else "Tap a glowing Pokémon on Board, or here")
    }

    private fun takePrizeAndReplace(winner: String, prize: Int, loser: String, place: String) = together(
        { tap(winner, "Prize $prize") },
        { tapPokemon(loser, place) }
    )

    private class Prompt(val board: String, val phone: String, val boardWaits: String, val phoneWaits: String)

    private val prompts = mapOf(
        Kind.Mulligan to Prompt("Look at your phone", "% has no Basic", "% is looking at your hand.", "% looks at your hand"),
        Kind.Bonus to Prompt("Choose extra cards", "Take extra cards?", "% chooses extra cards.", "% may take extra cards"),
        Kind.Active to Prompt("Choose your Active", "Choose your Active Pokémon", "% chooses an Active Pokémon.", "% chooses an Active Pokémon"),
        Kind.Bench to Prompt("Choose your Bench", "Choose your Bench", "% chooses Pokémon for the Bench.", "% chooses a Bench"),
        Kind.Menu to Prompt("Your turn", "Your turn", "%'s turn", ""),
        Kind.Prize to Prompt("Take a Prize", "Take a Prize", "% takes a Prize.", "% takes a Prize"),
        Kind.Replace to Prompt("Choose a new Active", "Choose a new Active", "% chooses a new Active.", "% chooses a new Active"),
        Kind.Lure to Prompt("Choose for Lure", "Choose %’s new Active", "% chooses from your Bench.", "% chooses from your Bench"),
        Kind.Energy to Prompt("Choose an Energy", "Choose an Energy", "% chooses an Energy.", "% chooses an Energy"),
        Kind.Trade to Prompt("Choose a card to trade", "Choose a card to trade", "% chooses a card to trade.", "% chooses a card to trade"),
        Kind.Retrieve to Prompt("Take back Energy", "Take back Energy", "% takes back Energy.", "% takes back Energy"),
        Kind.Lass to Prompt("Look at your phone", "%’s hand", "% is looking at your hand.", "% looks at your hand"),
        Kind.Discard to Prompt("Discard two cards", "Discard two cards", "% discards two cards.", "% discards two cards"),
        Kind.Search to Prompt("Search your deck", "Search your deck", "% searches the deck.", "% searches the deck"),
        Kind.Target to Prompt("Choose a Pokémon", "Choose %’s Pokémon", "% chooses one of your Pokémon.", "% chooses one of your Pokémon"),
        Kind.Strip to Prompt("Remove up to 2 Energy", "Remove up to 2 Energy", "% chooses Energy to remove.", "% chooses Energy to remove"),
        Kind.Find to Prompt("Take back a Trainer", "Take back a Trainer", "% takes back a Trainer.", "% takes back a Trainer"),
        Kind.Offer to Prompt("Choose a Pokémon to trade", "Choose a Pokémon to trade", "% chooses a Pokémon to trade.", "% chooses a Pokémon to trade"),
        Kind.Fetch to Prompt("Search your deck", "Choose a Pokémon from your deck", "% searches the deck.", "% searches the deck"),
        Kind.Weakness to Prompt("Choose a Weakness", "Choose a Weakness", "% chooses a new Weakness.", "% chooses a new Weakness"),
        Kind.Resistance to Prompt("Choose a Resistance", "Choose a Resistance", "% chooses a new Resistance.", "% chooses a new Resistance"),
        Kind.Return to Prompt("Put back two cards", "Put back two cards", "% puts two cards into the deck.", "% puts two cards into the deck"),
        Kind.Buzzap to Prompt("Choose the Energy type", "Choose the Energy type", "% chooses the type of the Energy.", "% chooses the type of the Energy")
    )

    private fun assertBoardAndPhonesSayTheSame(people: List<Int> = listOf(0, 1), names: List<String> = listOf("Ash", "Misty")) {
        val now = state
        for (player in people) {
            val other = names[1 - player]
            val own = now.asks.find { it.player == player }?.let { prompts.getValue(it.kind) }
            val awaited = now.asks.find { it.player != player }
            val table = table.words(player)
            val session = phones[player]
            fun board(text: String) = assertTrue("$text is not on side $player: $table", text.replace("%", other) in table)
            fun phone(id: String, text: String) = says(session, id, text.replace("%", other))
            val reading = browser(session, "eval", "screen === 'reader' || looking in USES") == "true"
            if (now.result != null) {
                board("Match over")
                phone("title", "Match over")
            } else if (own != null) {
                board(own.board)
                val onlyContinue = now.asks.any { it.player == player && it.options.isEmpty() }
                if (!reading) phone("title", if (onlyContinue) "No other Basic Pokémon" else own.phone)
            } else {
                val waits = prompts.getValue(awaited!!.kind)
                board(waits.boardWaits)
                if (awaited.kind != Kind.Menu) board("Wait for %")
                phone("status", waits.phoneWaits)
                wait(session, "document.querySelector('#title').textContent.includes('$other')")
            }
        }
    }

    private fun shot(name: String) {
        if (board().table != null) assertBoardAndPhonesSayTheSame()
        val folder = System.getenv("MATCH_CAPTURES") ?: return
        val step = board().step
        for (session in phones) wait(session, "view.step === $step && !document.body.classList.contains('sending')")
        table.capture(name)
        for ((session, who) in phones.zip(listOf("ash", "misty"))) {
            wait(session, "[...document.images].every(image => image.complete)")
            browser(session, "screenshot", "$folder/match-$name-$who.png")
        }
        assertEquals("the match moved during $name", step, board().step)
    }

    private val both get() = phones.zip(listOf("Ash", "Misty"))

    private fun play(vararg chances: Chance, people: List<Pair<String, String>> = both, match: () -> Unit) =
        host(chances.map { chance -> { decks -> Game(decks, chance) } }, people, match)

    private fun host(starts: List<(List<List<CardDef>>) -> Game>, people: List<Pair<String, String>> = both, match: () -> Unit) {
        assumeTrue(System.getenv("TEST_BROWSERS") == "1")
        val left = starts.toMutableList()
        server = TableServer("127.0.0.1", File("../../phone/hand.html").readText(), BOOK, freePort(), ::picture) {
            Match(BOOK, newGame = { decks, _ -> left.removeAt(0)(decks).also(games::add) })
        }
        server.start()
        table = LiveTable(server)
        try {
            for ((session, name) in people) {
                browser(session, "open", server.url)
                browser(session, "set", "viewport", "390", "844", "2")
                wait(session, "!document.querySelector('#rename').closest('[hidden]')")
                browser(session, "click", "#rename")
                browser(session, "fill", "#name", name)
                tap(session, "Save name")
                says(session, "player", name)
            }
            match()
            table.assertNoErrors()
        } finally {
            for ((session, _) in people) browser(session, "close")
            server.stop()
            table.close()
        }
    }

    // The first player, Horn Hazard three times and Poison Sting. Each player's cards in the order they come: seven in hand, the bonus card for Ash, six Prizes, then one a turn.
    private val planned get() = Script(true, true, true, true, false, tops = listOf(
        "65 35 44 102 102 6 91" + " 102" + " 99 99 90 64 30 94" + " 99 102 33 102 69 99 99 99",
        "98 98 99 24 75 94 81",
        "55 55 46 68 69 99 98" + " 98 98 99 94 84 93" + " 28 99 66 12 98 99 98"
    ))

    @Test fun aPlannedMatchIsWonByPrizesAndPlayedAgain() = play(planned, Dice(11), Dice(12)) {
        shot("01-lobby")
        table.tap("start")

        title(a, "Misty has no Basic")
        assertTrue("Misty has no Basic Pokémon" in table.words())
        shot("02-mulligan")
        tap(a, "Seen")
        tap(a, "Take 1 extra card")
        for (session in phones) title(session, "Choose your Active Pokémon")
        together(
            { tapCard(a, "Staryu"); tap(a, "Make Active") },
            { tapCard(b, "Nidoran"); tap(b, "Make Active") }
        )
        title(a, "Choose your Bench")
        title(b, "Choose your Bench")
        shot("03-setup")
        for (basic in listOf("Magikarp", "Bulbasaur")) { tapCard(a, basic); tap(a, "Put on Bench") }
        for (basic in listOf("Nidoran", "Charmander", "Vulpix", "Weedle")) { tapCard(b, basic); tap(b, "Put on Bench") }
        together({ tap(a, "Ready · 2 on Bench") }, { tap(b, "Ready · 4 on Bench") })

        title(a, "Your turn")
        title(b, "Ash’s turn")
        assertEquals(listOf(45, 47), board().table!!.sides.map { it.deck })
        tapCard(a, "Bill")
        shot("04-trainer")
        tap(a, "Cancel")
        aim(a, "Water Energy")
        shot("05-aiming")
        aimOnBoard(pokemon(0, "Staryu"))
        wait(a, "view.table.sides[0].energyUsed")
        tapMove(a, "Slap")
        title(b, "Your turn")
        assertEquals(20, active(1).left)

        aim(b, "Grass Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        tapCard(b, "Growlithe")
        tap(b, "Put on Bench")
        wait(b, "view.table.sides[1].bench.length === 5")
        answerOnBoard(1, "attack:0")
        title(a, "Your turn")
        assertEquals(10, active(0).left)

        aim(a, "Gyarados")
        aimOnBoard(pokemon(0, "Magikarp"))
        wait(a, "view.table.sides[0].bench[0].card === '6'")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        tapMove(a, "Slap")
        title(a, "Take a Prize")
        title(b, "Choose a new Active")
        shot("06-knock-out")
        takePrizeAndReplace(a, 1, b, "Bench 1")
        title(b, "Your turn")
        assertEquals("Nidoran ♂", BOOK.cards[active(1).card]!!.name)
        assertEquals(5, board().table!!.sides[0].prizes.count { it })

        aim(b, "Grass Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        answerOnBoard(1, "attack:0")
        title(b, "Take a Prize")
        answerOnBoard(1, "prize:5")
        answerOnBoard(0, "pokemon:${pokemon(0, "Gyarados")}")
        title(a, "Your turn")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        tap(a, "End turn")

        title(b, "Your turn")
        tapCard(b, "Tangela")
        tap(b, "Put on Bench")
        aim(b, "Fire Energy")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].energyUsed")
        table.tap("retreat")
        shot("07-retreat-energy")
        table.tap("pay 1")
        shot("08-retreat-target")
        tapMove(b, "Retreat")
        says(b, "status", "Choose the Energy to pay")
        tap(b, "Pay 1 Fire")
        tapPokemon(b, "Charmander")
        wait(b, "view.table.sides[1].active.card === '46'")
        assertEquals(mapOf("Grass" to 1), board().table!!.sides[1].bench.first { it.card == "55" }.energy)
        answerOnBoard(1, "end")

        title(a, "Your turn")
        aim(a, "Water Energy")
        aimOnBoard(pokemon(0, "Gyarados"))
        wait(a, "view.table.sides[0].energyUsed")
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        assertTrue("Charmander took 100 damage" in table.words())
        shot("09-weakness")
        takePrizeAndReplace(a, 2, b, "Nidoran")

        title(b, "Your turn")
        browser(a, "set", "offline", "on")
        says(a, "status", "Reconnecting…")
        Thread.sleep(4200)
        assertTrue("Phone away" in table.words())
        answerOnBoard(1, "attack:0")
        title(b, "Ash’s turn")
        browser(a, "set", "offline", "off")
        title(a, "Your turn")
        assertFalse("Phone away" in table.words())
        assertEquals(40, active(0).left)

        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 3, b, "Vulpix")
        title(b, "Your turn")
        aim(b, "Ninetales")
        tapTarget(b, "Active")
        wait(b, "view.table.sides[1].active.card === '12'")
        aim(b, "Fire Energy")
        assertNotNull(board().aim)
        browser(b, "reload")
        title(b, "Your turn")
        wait(b, "view.aim === null")
        assertNull(board().aim)
        aim(b, "Fire Energy")
        shot("10-aim-after-reload")
        aimOnBoard(pokemon(1, "Ninetales"))
        wait(b, "view.table.sides[1].energyUsed")
        tap(b, "End turn")

        title(a, "Your turn")
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 4, b, "Weedle")
        title(b, "Your turn")
        aim(b, "Grass Energy")
        aimOnBoard(pokemon(1, "Weedle"))
        wait(b, "view.table.sides[1].energyUsed")
        answerOnBoard(1, "attack:0")
        title(a, "Your turn")
        assertEquals(20, active(0).left)
        answerOnBoard(0, "attack:0")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 5, b, "Growlithe")
        title(b, "Your turn")
        tap(b, "End turn")
        title(a, "Your turn")
        shot("11-last-turn")
        answerOnBoard(0, "attack:0")

        title(a, "Match over")
        title(b, "Match over")
        assertEquals(Result(0, listOf(Reason.Prizes)), board().table!!.result)
        assertEquals(List(6) { false }, board().table!!.sides[0].prizes)
        assertTrue("You won!" in table.words())
        assertTrue("Ash won" in table.words())
        shot("12-result")
        val before = state.step
        tap(b, "Rematch")
        wait(a, "view.table.phase === 'Setup'")
        assertTrue(state.step < before)
        playOn("13-rematch") { it.step % 2 == 0 }
        shot("14-rematch-result")
        table.tap("rematch 1")
        wait(a, "view.table.phase === 'Setup'")
        assertFalse("Match over" in table.words())
    }

    private class Choice(val ask: Ask, val picks: List<Option>)

    private fun decide(state: State): Choice {
        val ask = state.asks.last()
        val plays = ask.options.filterIsInstance<Play>().filter { it.effect && !it.loses }
        fun first(kind: CardKind) = plays.find { cards[it.card].kind == kind }
        val attack = ask.options.filterIsInstance<Attack>().lastOrNull()
        val pick = when (ask.kind) {
            Kind.Menu -> first(CardKind.Pokemon)
                ?: plays.find { cards[it.card].kind == CardKind.Energy && it.target == state.sides[ask.player].active!!.id }
                ?: first(CardKind.Trainer)
                ?: ask.options.filterIsInstance<Swap>().firstOrNull { swap -> swap.from == state.sides[ask.player].active!!.id && state.sides[ask.player].bench.none { it.swapTurn == state.turn } }
                ?: attack
                ?: ask.options.filterIsInstance<Buzz>().firstOrNull { !it.loses && it.to == state.sides[ask.player].active!!.id }
                ?: ask.options.filterIsInstance<Retreat>().lastOrNull { it.pay.isNotEmpty() }
                ?: EndTurn
            Kind.Discard, Kind.Return -> return Choice(ask, ask.options.takeLast(2))
            Kind.Bonus, Kind.Prize, Kind.Strip -> ask.options.last()
            else -> ask.options.firstOrNull()
        }
        return Choice(ask, listOfNotNull(pick))
    }

    /** Plays any match to its end. Whatever Board offers is done there if [onBoard] says so, and on the phone otherwise. */
    private fun playOn(name: String, onBoard: (State) -> Boolean): Set<String> {
        var turns = 0
        val done = mutableSetOf<String>()
        while (state.result == null) {
            val now = state
            for (session in phones) wait(session, "view.table && view.step === ${now.step}")
            if (now.turn > turns) {
                turns = now.turn
                if (turns in listOf(1, 6)) shot("$name-turn-$turns")
            }
            assertBoardAndPhonesSayTheSame()
            val choice = decide(now)
            carryOut(now, choice, onBoard(now))
            done += nameOf(choice)
            val deadline = System.currentTimeMillis() + 10_000
            while (state.step == now.step) {
                assertTrue("${choice.ask} was not answered", System.currentTimeMillis() < deadline)
                Thread.sleep(20)
            }
        }
        for (session in phones) title(session, "Match over")
        println("$name: ${state.result} on turn ${state.turn} after ${state.step} answers")
        return done
    }

    private fun nameOf(card: Int) = cards[card].name.substringBefore(" ♂").substringBefore("'")
    private fun nameOf(choice: Choice) = when (val pick = choice.picks.singleOrNull()) {
        is Attack -> "Attack"
        is Retreat -> "Retreat"
        is Swap -> "Swap"
        is Buzz -> "Buzz"
        is Play -> if (pick.target == null) "Play" else "Target"
        else -> if (choice.ask.kind == Kind.Target) "Choose target" else choice.ask.kind.name
    }

    private fun place(state: State, pokemon: Int) = state.sides.firstNotNullOf { side ->
        val bench = side.bench.indexOfFirst { it.id == pokemon }
        if (side.active?.id == pokemon) "Active" else if (bench >= 0) "Bench ${bench + 1}" else null
    }

    private fun carryOut(state: State, choice: Choice, onBoard: Boolean) {
        val ask = choice.ask
        val session = phones[ask.player]
        if (ask.kind == Kind.Discard || ask.kind == Kind.Return) {
            val (keep, all) = if (ask.kind == Kind.Discard) "Discard this card" to "Discard 2 of 2" else "Put into the deck" to "Put back 2 of 2"
            val hand = state.sides[ask.player].hand
            for (card in choice.picks.map { (it as PickCard).card }) {
                val name = nameOf(card)
                tapCard(session, name, hand.filter { nameOf(it).startsWith(name) }.indexOf(card))
                tap(session, keep)
            }
            return tap(session, all)
        }
        val pick = choice.picks.singleOrNull() ?: return tap(session, "Continue")
        if (onBoard && pick is Retreat) {
            table.tap("retreat")
            val payments = ask.options.filterIsInstance<Retreat>().map { it.pay }.distinct()
            if (payments.size > 1) table.tap("pay ${payments.indexOf(pick.pay)}")
        }
        if (onBoard && pick is Swap) {
            table.tap("power Damage Swap")
            table.tap("give ${pick.from}")
            table.tap("take ${pick.to}")
            table.tap("swap ${ask.id} ${pick.key}")
            return table.tap("stay")
        }
        val electrodes = ask.options.filterIsInstance<Buzz>().map { it.from }.distinct().size
        if (onBoard && pick is Buzz) {
            table.tap("power Buzzap")
            if (electrodes > 1) table.tap("give ${pick.from}")
        }
        if (onBoard && pick in ask.onBoard()) return answerOnBoard(ask.player, pick.key)
        when (pick) {
            Seen -> tap(session, "Seen")
            is PickNumber -> tap(session, "Take ${pick.n} extra cards")
            is PickCard -> {
                tapCard(session, nameOf(pick.card))
                when (ask.kind) {
                    Kind.Active -> tap(session, "Make Active")
                    Kind.Bench -> { tap(session, "Put on Bench"); tap(session, "Ready · 1 on Bench") }
                    Kind.Trade, Kind.Offer -> tap(session, "Trade this card")
                    Kind.Search, Kind.Find, Kind.Fetch -> tap(session, "Take this card")
                    else -> { tap(session, "Take back"); tap(session, "Take back 1 of 2") }
                }
            }
            is Play -> if (pick.target == null) {
                tapCard(session, nameOf(pick.card))
                tap(session, if (cards[pick.card].kind == CardKind.Pokemon) "Put on Bench" else "Play")
            } else {
                aim(session, nameOf(pick.card))
                if (onBoard) aimOnBoard(pick.target) else tapTarget(session, place(state, pick.target))
            }
            is Attack -> tapMove(session, cards[state.sides[ask.player].active!!.stack.last()].attacks[pick.index].name)
            is Retreat -> {
                tapMove(session, "Retreat")
                if (ask.options.filterIsInstance<Retreat>().map { it.pay }.distinct().size > 1)
                    tap(session, "Pay " + chips(pick.pay))
                tapPokemon(session, place(state, pick.target))
            }
            is PickPokemon -> tapPokemon(session, place(state, pick.id))
            is PickPrize -> tap(session, "Prize ${pick.slot + 1}")
            is PickEnergy -> {
                val holder = state.sides.flatMap { listOfNotNull(it.active) + it.bench }.first { it.id == pick.pokemon }
                tap(session, "${called(pick.card)} Energy from ${cards[holder.stack.last()].name}")
            }
            is PickEnergies -> tap(session, "Remove " + if (pick.cards.isEmpty()) "nothing" else chips(pick.cards))
            is Swap -> {
                tap(session, "Damage Swap")
                tapPokemon(session, place(state, pick.from))
                tapMoved(session, place(state, pick.to), pick.amount)
                wait(session, "view.step > ${state.step}")
                tap(session, "Done")
            }
            is Buzz -> {
                tap(session, "Buzzap")
                if (electrodes > 1) tapPokemon(session, place(state, pick.from))
                tapPokemon(session, place(state, pick.to))
            }
            is PickType -> tap(session, if (pick.units == 1) pick.type.name else "2 ${pick.type}")
            EndTurn -> tap(session, "End turn")
        }
    }

    private fun tapMoved(session: String, place: String, amount: Int) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "[...[...document.querySelectorAll('.taker')].find(one => one.textContent.includes('$place')).querySelectorAll('button')]" +
            ".find(one => one.textContent === 'Move $amount').dataset.move = 1")
        browser(session, "click", "[data-move]")
    }

    private fun called(card: EnergyCard) = when {
        card.units == 1 -> card.type.name
        card.type == Energy.Colorless -> "Double Colorless"
        else -> "Electrode (2 ${card.type})"
    }

    private fun chips(cards: List<EnergyCard>) =
        cards.groupingBy(::called).eachCount().map { (name, count) -> "$count $name" }.joinToString(" ")

    // This shuffle asks every kind of question except those after a mulligan.
    private val varied get() = Dice(7368)
    private val battle = setOf("Target", "Play", "Attack", "Retreat", "Lure", "Energy", "Prize", "Replace", "Menu")

    private fun wholeMatch(name: String, onBoard: Boolean) = play(varied) {
        table.tap("start")
        val done = playOn(name) { onBoard }
        assertEquals(emptySet<String>(), battle + "Trade" + "Retrieve" + "Lass" - done)
    }

    @Test fun aWholeMatchWithEveryBattleActionOnBoard() = wholeMatch("15-board", true)

    @Test fun aWholeMatchWithEveryActionOnThePhones() = wholeMatch("16-phones", false)

    private val newDecks = listOf("Zap!", "Blackout")

    private fun withNewDecks(chance: Chance) = with(newDecks, chance)
    private fun with(decks: List<String>, chance: Chance) = listOf { _: List<List<CardDef>> -> Game(decks.map(BOOK::deck), chance) }

    @Test fun aWholeMatchBetweenZapAndBlackout() = host(withNewDecks(Dice(10090))) {
        table.tap("start")
        val done = playOn("17-new-decks") { it.step % 2 == 0 }
        assertEquals(emptySet<String>(), setOf("Target", "Play", "Attack", "Prize", "Replace", "Discard", "Search", "Choose target", "Strip") - done)
    }

    @Test fun theNewChoicesAreAskedOnTheRightScreens() = host(listOf { _ ->
        val chance = Script(false, false, tops = listOf("100"), dealt = newDecks.flatMap(BOOK::deck))
        Table(9, 0, chance, newDecks) { a, b -> listOf(
            a.side(a.pokemon(1, "50 29", "101 101"), a.pokemon(3, "53", "100 100"), a.pokemon(4, "50"), hand = "71 80 88 101 94", discard = ""),
            b.side(b.pokemon(2, "52", "97 97 102"), b.pokemon(5, "63", "102"), hand = "79 97 84", discard = ""))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        tapCard(a, "Computer Search")
        tap(a, "Play")
        title(a, "Discard two cards")
        shot("18-discard")
        tapCard(a, "Psychic Energy")
        tap(a, "Discard this card")
        wait(a, "[...document.querySelectorAll('#dock button')].find(one => one.textContent === 'Discard 1 of 2').disabled")
        tapCard(a, "Potion")
        tap(a, "Discard this card")
        shot("19-discard-ready")
        tap(a, "Discard 2 of 2")
        title(a, "Search your deck")
        assertFalse("Drowzee" in browser(b, "eval", "JSON.stringify(view)") || table.words().any { "Drowzee" in it })
        shot("20-search")
        tapCard(a, "Drowzee")
        tap(a, "Take this card")
        wait(a, "view.hand.some(({ card }) => card === '49')")

        aim(a, "Defender")
        aimOnBoard(1)
        wait(a, "view.table.sides[0].active.defenders === 1")
        assertTrue("Defender -20" in table.words())
        wait(b, "condition(view.table.sides[0].active).includes('Defender ×1')")
        assertEquals("Target is not Asleep", browser(a, "eval",
            "[...document.querySelectorAll('.move:disabled')].find(one => one.textContent.startsWith('Dream Eater')).querySelector('small').lastChild.textContent").trim('"'))
        shot("21-defender")
        tapMove(a, "Hypnosis")

        title(b, "Your turn")
        assertTrue("Asleep" in table.words())
        assertEquals("Asleep,Asleep", browser(b, "eval",
            "[...document.querySelectorAll('.move:disabled small')].map(one => one.lastChild.textContent).join()").trim('"'))
        shot("22-asleep")
        aim(b, "Super Energy Removal")
        shot("23-pay-with")
        tapTarget(b, "Active")
        title(b, "Choose an Energy")
        answerOnBoard(1, "energy:2:Water")
        title(b, "Choose Ash’s Pokémon")
        shot("24-target")
        tapPokemon(b, "Bench 1")
        title(b, "Remove up to 2 Energy")
        says(b, "status", "From Magnemite · here or on Board")
        shot("25-strip")
        answerOnBoard(1, "energies:3:Lightning,Lightning")
        wait(b, "view.table.sides[0].bench[0].energy.Lightning === undefined")
        tap(b, "End turn")

        title(a, "Your turn")
        wait(a, "view.table.sides[0].active.defenders === 0")
        shot("26-dream-eater")
        answerOnBoard(0, "attack:1")
        title(a, "Take a Prize")
        takePrizeAndReplace(a, 1, b, "Squirtle")
        title(b, "Your turn")
    }

    private val famous = listOf("Haymaker", "Rain Dance")
    private val famousChoices = setOf("Target", "Play", "Attack", "Prize", "Replace", "Discard", "Search", "Find", "Offer", "Fetch")

    @Test fun aWholeMatchBetweenFamousDecksOnBoard() = host(with(famous, Dice(FAMOUS_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), famousChoices - playOn("28-famous-board") { true })
    }

    @Test fun aWholeMatchBetweenFamousDecksOnThePhones() = host(with(famous, Dice(FAMOUS_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), famousChoices - playOn("29-famous-phones") { false })
    }

    @Test fun haymakersChoicesAreAskedOnTheRightScreens() = host(listOf { _ ->
        Table(9, 0, decks = listOf("Haymaker", "Haymaker")) { a, b -> listOf(
            a.side(a.pokemon(1, "7", "97 100 96"), a.pokemon(3, "20", "96"), hand = "74 74 78 78 97 100 84 91 96 92", discard = "88 97"),
            b.side(b.pokemon(2, "20", "100 97 96"), hand = "78 97", discard = ""))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        assertTrue("×2" in table.words(0) && "×2" in table.words(1))
        wait(a, "document.querySelector('#hand .pokemon').textContent.includes('1 Double Colorless')")
        shot("30-double-colorless")
        table.tap("retreat")
        shot("31-double-colorless-pays")
        table.tap("stay")

        fun payWith(vararg names: String) {
            tapCard(a, "Item Finder")
            tap(a, "Play")
            title(a, "Discard two cards")
            says(a, "status", "Item Finder costs two cards from your hand")
            for (name in names) { tapCard(a, name); tap(a, "Discard this card") }
            tap(a, "Discard 2 of 2")
            title(a, "Take back a Trainer")
        }
        payWith("Fighting Energy", "PlusPower")
        shot("32-item-finder")
        answerOnBoard(0, "card:${inDiscard(0, "88")}")
        wait(a, "view.hand.some(({ card }) => card === '88')")
        payWith("Lightning Energy", "Bill")
        tapCard(a, "PlusPower")
        tap(a, "Take this card")
        wait(a, "view.hand.some(({ card }) => card === '84')")

        aim(a, "Energy Removal")
        aimOnBoard(2)
        title(a, "Choose an Energy")
        tap(a, "Double Colorless Energy from Electabuzz")
        wait(a, "!view.table.sides[1].active.energy.Colorless2")

        aim(a, "Scoop Up")
        aimOnBoard(1)
        title(a, "Choose a new Active")
        tapPokemon(a, "Bench 1")
        title(a, "Your turn")
        wait(a, "view.hand.some(({ card }) => card === '7')")

        tapCard(a, "Scoop Up")
        says(a, "status", "Are you sure?")
        Thread.sleep(1000)
        assertNull("Board learns nothing before the warning is accepted", board().aim)
        assertTrue(browser(a, "eval", "!document.querySelector('.targets')").contains("true"))
        tap(a, "Play it anyway")
        says(a, "status", "Tap a glowing Pokémon on Board, or here")
        shot("33-last-pokemon")
        assertEquals(listOf(3), board().aim!!.targets)
        tap(a, "Cancel")
        wait(a, "view.aim === null")
        tap(a, "End turn")

        title(b, "Your turn")
        tapCard(b, "Scoop Up")
        says(b, "status", "Are you sure?")
        tap(b, "Play it anyway")
        assertNull(state.result)
        tapTarget(b, "Active")
        title(b, "Match over")
        assertEquals(Result(0, listOf(Reason.NoPokemon)), state.result)
    }

    @Test fun rainDanceIsShownAndUsedOnBoardAndPhone() = host(listOf { _ ->
        val chance = object : Chance {
            override fun flip() = true
            override fun shuffle(cards: List<Int>) = cards
        }
        Table(9, 0, chance, listOf("Rain Dance", "Haymaker")) { a, b -> listOf(
            a.side(a.pokemon(1, "63", "102"), a.pokemon(3, "35"), hand = "76 77 2 35 102 102 102 102 102 102"), b.side(b.pokemon(2, "20", "100")))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        wait(a, "!document.querySelector('#hand .power')")
        aim(a, "Pokémon Breeder")
        shot("35-breeder")
        aimOnBoard(1)
        wait(a, "view.table.sides[0].active.card === '2'")
        wait(a, "document.querySelector('#hand .power').textContent.startsWith('Rain Dance is on.')")
        assertTrue(table.words(0).containsAll(listOf("Rain Dance: any number of Water", "Rain Dance")))
        shot("36-rain-dance")
        aim(a, "Water Energy")
        shot("37-rain-dance-aim")
        aimOnBoard(1)
        wait(a, "view.table.sides[0].active.energy.Water === 2")
        aim(a, "Water Energy")
        tapTarget(a, "Active")
        wait(a, "view.table.sides[0].active.energy.Water === 3")
        aim(a, "Water Energy")
        tapTarget(a, "Bench 1")
        wait(a, "view.table.sides[0].bench[0].energy.Water === 1")
        assertFalse(board().table!!.sides[0].energyUsed)
        assertTrue("Energy this turn: not used yet" in table.words(0))

        tapCard(a, "Pokémon Trader")
        tap(a, "Play")
        title(a, "Choose a Pokémon to trade")
        shot("38-trader-offer")
        tapCard(a, "Magikarp")
        tap(a, "Trade this card")
        title(a, "Choose a Pokémon from your deck")
        shot("39-trader-fetch")
        tapCard(a, "Gyarados")
        tap(a, "Take this card")
        wait(a, "view.hand.some(({ card }) => card === '6')")
        assertTrue("Ash traded Magikarp for Gyarados" in table.words(1))
        tap(a, "End turn")

        title(b, "Your turn")
        tapMove(b, "Thundershock")
        title(a, "Your turn")
        assertEquals(listOf(80, 0), listOf(active(0).left, active(1).damage))
        wait(a, "document.querySelector('#hand .power').textContent === 'Rain Dance is off: Blastoise is Paralyzed.'")
        assertTrue("Rain Dance is off: Paralyzed" in table.words(0))
        shot("40-rain-dance-off")
        aim(a, "Water Energy")
        tapTarget(a, "Active")
        wait(a, "view.table.sides[0].energyUsed")
        tapCard(a, "Water Energy")
        wait(a, "document.querySelector('#dock').textContent.includes('You already attached an Energy this turn. Rain Dance is off: Blastoise is Paralyzed')")
        tap(a, "Back")
        tap(a, "End turn")
        title(b, "Your turn")
        tap(b, "End turn")

        title(a, "Your turn")
        aim(a, "Water Energy")
        tapTarget(a, "Active")
        wait(a, "view.table.sides[0].active.energy.Water === 5")
        tapMove(a, "Hydro Pump")
        title(b, "Your turn")
        assertEquals(60, active(1).damage)
    }

    private val magazine = listOf("Better Machamp", "Dazed and Confused")
    private val magazineChoices = setOf("Target", "Play", "Attack", "Prize", "Replace", "Weakness", "Resistance")

    @Test fun aWholeMatchBetweenMagazineDecksOnBoard() = host(with(magazine, Dice(MAGAZINE_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), magazineChoices - playOn("41-magazine-board") { true })
    }

    @Test fun aWholeMatchBetweenMagazineDecksOnThePhones() = host(with(magazine, Dice(MAGAZINE_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), magazineChoices - playOn("42-magazine-phones") { false })
    }

    @Test fun aNewWeaknessAndStrikesBackAreShownOnBoardAndPhone() = host(listOf { _ ->
        Table(9, 0, Script(false, false), halves = listOf(mixed("39 52 34 8 95", "97"), BOOK.deck("Dazed and Confused"))) { a, b -> listOf(
            a.side(a.pokemon(1, "39", "97 97"), a.pokemon(3, "52 34 8"), hand = "95"), b.side(b.pokemon(2, "51", "99 99")))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        tapMove(a, "Conversion 1")
        title(a, "Choose a Weakness")
        says(a, "status", "For Koffing · here or on Board")
        shot("43-weakness")
        tap(a, "Fire")
        title(b, "Your turn")
        assertTrue(table.words(1).containsAll(listOf("Weak Fire", "Koffing is now weak to Fire")))
        wait(b, "document.querySelector('#hand .pokemon').textContent.includes('Now weak to Fire')")
        shot("44-new-weakness")
        tapMove(b, "Foul Gas")
        title(a, "Your turn")
        aim(a, "Switch")
        aimOnBoard(3)
        wait(a, "view.table.sides[0].active.card === '8'")
        answerOnBoard(0, "end")
        title(b, "Your turn")
        tapMove(b, "Foul Gas")
        title(a, "Your turn")
        assertEquals(listOf(90, 40), listOf(active(0).left, active(1).left))
        assertTrue("Strikes Back off" in table.words(0))
        wait(a, "document.querySelector('#hand .pokemon').textContent.includes('Strikes Back off')")
        shot("45-strikes-back")
    }

    @Test fun damageSwapIsUsedOnBoardAndPhone() = host(listOf { _ ->
        Table(9, 0, Script(tops = listOf("97"), dealt = List(2) { BOOK.deck("Damage Swap") }.flatten()), listOf("Damage Swap", "Damage Swap")) { a, b -> listOf(
            a.side(a.pokemon(1, "52 34 8", "97 97 97", 80), a.pokemon(3, "43 32 1"), a.pokemon(4, "3", "96"), a.pokemon(5, "3"), hand = "85 83 97 97 88"),
            b.side(b.pokemon(2, "3", "96 96"), b.pokemon(6, "43 32 1")))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        assertTrue(table.words(0).containsAll(listOf("Damage Swap: move damage freely", "Damage", "Swap")))
        shot("46-damage-swap")
        table.tap("power Damage Swap")
        assertTrue("Tap the Pokémon that gives its damage away." in table.words(0))
        shot("47-swap-from")
        table.tap("give 1")
        shot("48-swap-to")
        table.tap("take 4")
        assertTrue(table.words(0).containsAll(listOf("Move 10", "Move 80")))
        shot("49-swap-amount")
        table.tap("swap ${askOf(0)} swap:1:4:10")
        wait(a, "view.table.sides[0].active.damage === 70")
        assertTrue("the choice stays for more", table.words(0).containsAll(listOf("Move 10", "Move 70")))
        table.tap("swap ${askOf(0)} swap:1:4:70")
        wait(a, "view.table.sides[0].active.damage === 0")
        table.tap("stay")
        assertTrue("End turn" in table.words(0))

        tap(a, "Damage Swap")
        says(a, "status", "Tap the Pokémon that gives its damage away")
        shot("50-phone-from")
        tapPokemon(a, "Bench 2")
        says(a, "status", "From Chansey, 8 counters left. Who takes it?")
        shot("51-phone-to")
        tapMoved(a, "Bench 3", 10)
        wait(a, "view.table.sides[0].bench[2].damage === 10")
        says(a, "status", "From Chansey, 7 counters left. Who takes it?")
        tapMoved(a, "Bench 3", 70)
        wait(a, "view.table.sides[0].bench[2].damage === 80")
        says(a, "status", "Tap the Pokémon that gives its damage away")
        tap(a, "Done")

        tapCard(a, "Pokémon Center")
        tap(a, "Play")
        wait(a, "view.table.sides[0].bench.every(({ damage }) => damage === 0)")
        assertEquals(mapOf("Colorless2" to 1), board().table!!.sides[0].bench[1].energy)
        wait(a, "document.querySelector('#hand .power').textContent.includes('There is no damage to move now.')")
        assertTrue("Damage Swap: no damage to move" in table.words(0))
        tapCard(a, "Maintenance")
        tap(a, "Play")
        title(a, "Put back two cards")
        shot("52-maintenance")
        tapCard(a, "Fighting Energy")
        tap(a, "Put into the deck")
        tapCard(a, "Fighting Energy", 1)
        tap(a, "Put into the deck")
        tap(a, "Put back 2 of 2")
        wait(a, "view.hand.length === 2")
        assertTrue("Ash put 2 cards into the deck" in table.words(1))
        tap(a, "End turn")
        title(b, "Your turn")
        shot("53-swap-other-turn")
    }

    private val powers = listOf("Damage Swap", "Buzzapdos")
    private val powerChoices = setOf("Target", "Play", "Attack", "Prize", "Replace", "Swap", "Return", "Buzz", "Buzzap")

    @Test fun aWholeMatchBetweenPowerDecksOnBoard() = host(with(powers, Dice(SWAP_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), powerChoices - playOn("54-powers-board") { true })
    }

    @Test fun aWholeMatchBetweenPowerDecksOnThePhones() = host(with(powers, Dice(SWAP_SEED))) {
        table.tap("start")
        assertEquals(emptySet<String>(), powerChoices - playOn("55-powers-phones") { false })
    }

    @Test fun buzzapIsClearOnBoardAndPhone() = host(listOf { _ ->
        Table(9, 0, Script(), listOf("Buzzapdos", "Rain Dance")) { a, b -> listOf(
            a.side(a.pokemon(1, "16", "100 100"), a.pokemon(3, "67 21"), a.pokemon(4, "67 21", "100"), a.pokemon(5, "48"), hand = "82"),
            b.side(b.pokemon(2, "63", "102"), b.pokemon(6, "63"), prizes = 3))
        }.game
    }) {
        table.tap("start")
        title(a, "Your turn")
        assertTrue(table.words(0).containsAll(listOf("Buzzap: Electrode becomes 2 Energy", "Buzzap")))
        shot("56-buzzap")
        table.tap("power Buzzap")
        assertTrue("Tap the Electrode to Knock Out." in table.words(0))
        table.tap("give 3")
        assertTrue("The opponent takes a Prize. Tap who gets its 2 Energy." in table.words(0))
        shot("57-buzzap-holder")
        answerOnBoard(0, "buzzap:3:1")
        title(a, "Choose the Energy type")
        shot("58-buzzap-type")
        answerOnBoard(0, "type:Lightning")
        title(b, "Take a Prize")
        assertTrue("Electrode: 2 Lightning Energy for Zapdos" in table.words(1))
        shot("59-buzzap-prize")
        answerOnBoard(1, "prize:0")
        title(a, "Your turn")
        wait(a, "document.querySelector('#hand .pokemon').textContent.includes('1 Electrode (2 Lightning)')")

        tap(a, "Buzzap")
        says(a, "status", "Tap the Pokémon that gets the 2 Energy")
        assertTrue(browser(a, "eval", "document.querySelector('#question').textContent").contains("Electrode is Knocked Out and Misty takes a Prize."))
        shot("60-phone-buzzap")
        tapPokemon(a, "Bench 2")
        title(a, "Choose the Energy type")
        shot("61-phone-type")
        tap(a, "2 Water")
        title(b, "Take a Prize")
        tap(b, "Prize 2")
        title(a, "Your turn")
        assertEquals(mapOf("Water2" to 1), board().table!!.sides[0].bench.single().energy)
        shot("62-after-buzzap")
        tapMove(a, "Thunderbolt")
        title(a, "Take a Prize")
        assertEquals(emptyMap<String, Int>(), active(0).energy)
    }

    private fun inDiscard(player: Int, number: String) = state.sides[player].discard.first { cards[it].number == number }

    private fun captureSolo(name: String, vararg screens: String) {
        val folder = System.getenv("MATCH_CAPTURES") ?: return
        table.capture("computer-$name")
        for (selector in screens) {
            browser(a, "scrollintoview", selector)
            browser(a, "screenshot", "$folder/match-computer-$name-phone-${screens.indexOf(selector) + 1}.png")
        }
    }

    private fun tapDeck(section: Int, name: String, session: String = a) {
        wait(session, "performance.now() > guardedUntil && !sending")
        browser(session, "eval", "{ const deck = [...document.querySelectorAll('#choices section')[$section].querySelectorAll('button')].find(one => one.textContent.startsWith('$name')); " +
            "deck.dataset.deck = $section; deck.scrollIntoView({ block: 'center' }) }")
        browser(session, "click", "[data-deck='$section']")
    }

    private val oneAttackFromTheEnd = { _: List<List<CardDef>> ->
        Table(9, 0, Script()) { a, b -> listOf(a.side(a.pokemon(1, "65", "102")), b.side(b.pokemon(2, "46", damage = 40))) }.game
    }
    private val dealt = { decks: List<List<CardDef>> -> Game(decks, Dice(12)) }

    private fun assertInLobby(players: List<Pair<String, String>>, sessions: List<String>) {
        for (session in sessions) {
            title(session, "Ready to start")
            wait(session, "!document.querySelector('#lobby').hidden")
        }
        assertNull(board().table)
        assertEquals(players, board().players.map { it.name to it.deck })
        assertTrue(table.words().containsAll(listOf("Scan to join", "Start")))
    }

    private fun assertPlaying(sessions: List<String>, decks: List<String>) {
        for ((player, session) in sessions.withIndex()) wait(session, "view.table && view.player === $player")
        assertEquals(decks, board().players.map { it.deck })
        for ((player, name) in decks.withIndex()) {
            val numbers = synchronized(server) { games.last().let { game -> game.state.sides[player].hand.map { game.cards[it].number } } }
            assertTrue("$name: $numbers", BOOK.deck(name).map { it.number }.containsAll(numbers))
        }
    }

    private fun endMatchOnBoard() {
        table.tap("menu")
        table.tap("ask-end")
        assertNotNull(board().table)
        table.tap("end-match")
    }

    @Test fun twoPeopleChangeDecksAfterAMatchAndDuringOne() = host(listOf(oneAttackFromTheEnd, dealt, dealt)) {
        val url = server.url
        table.tap("start")
        title(a, "Your turn")
        tapMove(a, "Slap")
        for (session in phones) title(session, "Match over")
        shot("27-change-decks")
        table.tap("change-decks@far")
        assertInLobby(listOf("Ash" to "Overgrowth", "Misty" to "Brushfire"), phones)
        table.tap("deck 0 Zap!")
        tapDeck(1, "Blackout", b)
        wait(a, "view.players[1].deck === 'Blackout'")
        tap(b, "Start")
        assertPlaying(phones, listOf("Zap!", "Blackout"))

        endMatchOnBoard()
        assertInLobby(listOf("Ash" to "Zap!", "Misty" to "Blackout"), phones)
        tapDeck(1, "Brushfire", a)
        wait(b, "view.players[0].deck === 'Brushfire'")
        table.tap("start")
        assertPlaying(phones, listOf("Brushfire", "Blackout"))
        assertEquals(url, server.url)
    }

    @Test fun onePersonChangesDecksAgainstTheComputerAndThenASecondPersonJoins() =
        host(listOf(oneAttackFromTheEnd, dealt, dealt), people = listOf(a to "Ash")) {
            table.tap("computer 1")
            table.tap("start")
            title(a, "Your turn")
            tapMove(a, "Slap")
            title(a, "Match over")
            tap(a, "Change decks")
            assertInLobby(listOf("Ash" to "Overgrowth", COMPUTER to "Brushfire"), listOf(a))
            tapDeck(2, "Zap!")
            wait(a, "view.players[1].deck === 'Zap!'")
            tapDeck(1, "Blackout")
            wait(a, "view.players[0].deck === 'Blackout'")
            tap(a, "Start")
            assertPlaying(listOf(a), listOf("Blackout", "Zap!"))

            endMatchOnBoard()
            assertInLobby(listOf("Ash" to "Blackout", COMPUTER to "Zap!"), listOf(a))
            try {
                browser(b, "open", server.url)
                assertInLobby(listOf("Ash" to "Blackout", "" to "Zap!"), phones)
                tapDeck(1, "Overgrowth", b)
                wait(a, "view.players[1].deck === 'Overgrowth'")
                tap(b, "Start")
                assertPlaying(phones, listOf("Blackout", "Overgrowth"))
            } finally {
                browser(b, "close")
            }
        }

    /** One person with one phone. Nothing here answers for the computer: only the table asks it to move. */
    private fun againstTheComputer(name: String, own: String, theirs: String, seed: Long, onBoard: Boolean, rounds: Int = 2) = play(Dice(seed), Dice(seed + 1), people = listOf(a to "Ash")) {
        title(a, "Who do you play?")
        captureSolo("$name-lobby", "#app")
        if (onBoard) {
            table.tap("computer 1")
            table.tap("deck 1 $theirs@far")
            table.tap("deck 0 $own")
        } else {
            tap(a, COMPUTER)
            wait(a, "document.querySelectorAll('#choices section').length === 3")
            tapDeck(2, theirs)
            wait(a, "view.players[1].deck === '$theirs'")
            tapDeck(1, own)
        }
        wait(a, "view.players[0].deck === '$own' && view.players[1].deck === '$theirs'")
        title(a, "Ready to start")
        captureSolo("$name-decks", "#seat", "#choices section:last-child")
        if (onBoard) table.tap("start") else tap(a, "Start")
        wait(a, "view.table")
        repeat(rounds) { round ->
            var seenTurn = false
            var lastStep = -1
            var changed = System.currentTimeMillis()
            while (state.result == null) {
                val now = state
                if (now.step != lastStep) {
                    lastStep = now.step
                    changed = System.currentTimeMillis()
                }
                val asked = now.asks.find { it.player == 0 }
                if (asked == null) {
                    assertTrue("the computer waits at ${now.asks}", System.currentTimeMillis() - changed < 20_000)
                    if (!seenTurn && now.turn > 2 && now.player == 1 && now.asks.any { it.kind == Kind.Menu } && now.events.last().kind in listOf(Happening.Bench, Happening.Evolve, Happening.Attach, Happening.Trainer)) {
                        seenTurn = true
                        assertTrue(table.words(0).containsAll(listOf("Computer's turn", "Computer plays")))
                        wait(a, "/^(Put|Evolved|Attached|Played|.* retreats)/.test(document.querySelector('#status').textContent)")
                        captureSolo("$name-turn", "#app")
                    }
                    Thread.sleep(100)
                    continue
                }
                wait(a, "view.table && view.step >= ${now.step}")
                if (state.step != now.step) continue
                if (now.asks.size == 1) assertBoardAndPhonesSayTheSame(listOf(0), listOf("Ash", COMPUTER))
                val choice = decide(now.copy(asks = listOf(asked)))
                carryOut(now, choice, onBoard)
                val deadline = System.currentTimeMillis() + 10_000
                while (state.asks.any { it.id == asked.id }) {
                    assertTrue("$asked was not answered", System.currentTimeMillis() < deadline)
                    Thread.sleep(20)
                }
            }
            title(a, "Match over")
            assertTrue(seenTurn)
            println("$name against the computer: ${state.result} on turn ${state.turn} after ${state.step} answers")
            if (round < rounds - 1) {
                if (onBoard) table.tap("rematch 0") else tap(a, "Rematch")
                wait(a, "view.table.result === null")
            }
        }
    }

    @Test fun onePersonPlaysTheComputerWithTheBattleOnBoard() = againstTheComputer("board", "Zap!", "Blackout", 21, true)

    @Test fun rainDanceAgainstTheComputersHaymakerOnBoard() = againstTheComputer("famous-board", "Rain Dance", "Haymaker", 41, true, rounds = 1)

    @Test fun betterMachampAgainstTheComputersDazedAndConfusedOnBoard() = againstTheComputer("magazine-board", "Better Machamp", "Dazed and Confused", 41, true, rounds = 1)

    @Test fun dazedAndConfusedAgainstTheComputersBetterMachampOnThePhone() = againstTheComputer("magazine-phone", "Dazed and Confused", "Better Machamp", 53, false, rounds = 1)

    @Test fun damageSwapAgainstTheComputersBuzzapdosOnBoard() = againstTheComputer("powers-board", "Damage Swap", "Buzzapdos", 177, true, rounds = 1)

    @Test fun buzzapdosAgainstTheComputersDamageSwapOnThePhone() = againstTheComputer("powers-phone", "Buzzapdos", "Damage Swap", 0, false, rounds = 1)

    @Test fun haymakerAgainstTheComputersRainDanceOnThePhone() = againstTheComputer("famous-phone", "Haymaker", "Rain Dance", 53, false, rounds = 1)

    @Test fun onePersonPlaysTheComputerWithOnlyThePhone() = againstTheComputer("phone", "Blackout", "Zap!", 31, false)
}
