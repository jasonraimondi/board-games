package pokemon

import kotlinx.serialization.decodeFromString
import org.junit.Assert.*
import org.junit.Test

/** Nothing sent to Board or to the other phone may depend on which deck a player chose. */
class SecretDecksTest {
    private class Told(val others: List<String>, val own: List<String>)

    /** Both have a Basic Pokémon in the first hand, because a hand without one is shown to everybody. */
    private fun fairDeal(decks: List<List<CardDef>>) = Game(decks, object : Chance {
        val cards = decks.flatten()
        override fun flip() = true
        override fun shuffle(cards: List<Int>) = cards.sortedBy { this.cards[it].kind != CardKind.Pokemon || this.cards[it].stage > 0 }
    })

    private class Recording(private val match: Match, private val tokens: List<String>, private val secret: Int) {
        private val others = mutableListOf<String>()
        private val own = mutableListOf<String>()

        fun note() {
            others += match.board()
            for ((phone, token) in tokens.withIndex()) (if (phone == secret) own else others) += match.phone("status", token).body
        }

        fun act(command: String) {
            others += "$command ${match.act(command)}"
            note()
        }

        fun send(phone: Int, action: String, text: String = "") {
            val status = match.phone(action, tokens[phone], text).status
            assertEquals("$action $text", 200, status)
            note()
        }

        fun told() = Told(others, own)
    }

    private fun lobbyAndStart(secret: Int, deck: String, next: String): Told {
        val match = Match(BOOK, { 0L }, { decks, _ -> fairDeal(decks) })
        val tokens = List(2) { match.phone("join", null).cookie!! }
        return Recording(match, tokens, secret).apply {
            note()
            act("start")
            send(secret, "deck", "$secret $next")
            send(secret, "deck", "$secret $deck")
            act("start")
            send(1 - secret, "deck", "${1 - secret} Haymaker")
            act("swap-sides")
            tokens.forEach { match.phone("join", it) }
            note()
            act("start")
            val player = 1 - secret
            val ask = json.decodeFromString<PhoneView>(match.phone("status", tokens[secret]).body).ask!!
            assertEquals(player, ask.player)
            send(secret, "answer", "${ask.id} ${ask.options.first().key}")
        }.told()
    }

    private fun afterAMatch(secret: Int, deck: String, next: String): Told {
        val result = MOMENTS.first { it.name == "result" }.state!!
        val match = Match(BOOK, { 0L }, { _, _ -> Rehearsal(listOf(result)) })
        val tokens = List(2) { match.phone("join", null).cookie!! }
        return Recording(match, tokens, secret).apply {
            send(secret, "deck", "$secret $deck")
            send(1 - secret, "deck", "${1 - secret} Haymaker")
            act("start")
            act("rematch")
            act("change-decks")
            send(secret, "deck", "$secret $next")
            act("start")
            send(1 - secret, "deck", "${1 - secret} Haymaker")
            act("start")
        }.told()
    }

    private fun assertSecret(play: (Int, String, String) -> Told) {
        for (secret in 0..1) {
            val first = play(secret, DECKS[0], DECKS[1])
            for ((i, deck) in DECKS.withIndex()) {
                val told = play(secret, deck, DECKS[(i + 3) % DECKS.size])
                assertEquals("$deck on phone $secret", first.others, told.others)
                assertTrue(deck, told.own.any { "\"deck\":\"$deck\"" in it })
                if (i > 0) assertNotEquals(deck, first.own, told.own)
            }
        }
    }

    @Test fun nobodyLearnsTheDeckInTheLobbyOrAtTheStart() = assertSecret(::lobbyAndStart)

    @Test fun nobodyLearnsWhetherADeckWasKeptOrChangedAfterAMatch() = assertSecret(::afterAMatch)

    @Test fun boardNamesNoDeckOfTheComputerAndItsPersonOnlyTheOneTheyChose() {
        val result = MOMENTS.first { it.name == "result" }.state!!
        fun play(theirs: String): Triple<String, String, String> {
            val match = Match(BOOK, { 0L }, { _, _ -> Rehearsal(listOf(result)) })
            val phone = match.phone("join", null).cookie!!
            match.chooseDecks(phone)
            assertTrue(match.act("computer 1"))
            assertEquals(200, match.phone("deck", phone, "1 $theirs").status)
            val lobby = match.board()
            assertTrue(match.act("start"))
            return Triple(lobby + match.board(), match.phone("status", phone).body, match.save().decks[1])
        }
        val boards = DECKS.map { play(it) }.onEachIndexed { i, (_, person, dealt) ->
            assertEquals(DECKS[i], dealt)
            assertEquals(DECKS[i], json.decodeFromString<PhoneView>(person).computerDeck)
        }.map { it.first }
        val surprises = List(60) { play("") }
        assertTrue(surprises.map { it.third }.toSet().size > 5)
        assertEquals("the drawn deck changes what the person is told", 1, surprises.map { it.second }.toSet().size)
        assertEquals(1, (boards + surprises.map { it.first }).toSet().size)
    }

    @Test fun whoeverTakesASeatLearnsNoDeckChosenThereBefore() {
        val match = Match(BOOK, { 0L })
        val first = match.phone("join", null).cookie!!
        match.chooseDecks(first)
        assertTrue(match.act("computer 1"))
        assertEquals(200, match.phone("deck", first, "1 Zap!").status)
        val second = match.phone("join", null)
        assertFalse("Zap!" in second.body || "Zap!" in match.phone("status", first).body)
        match.chooseDecks(second.cookie!!)
        assertTrue(match.act("release 0"))
        val newcomer = json.decodeFromString<PhoneView>(match.phone("join", null).body)
        assertEquals(0 to null, newcomer.player to newcomer.deck)
        assertEquals(listOf(false, true), newcomer.players.map { it.chosen })
    }

    @Test fun boardOffersAFoundTrainerWithoutItsPlaceInTheDeckList() {
        val table = Table(9, 0, decks = listOf("Haymaker", "Haymaker")) { a, b -> listOf(
            a.side(a.pokemon(1, "7"), hand = "74 97 100", discard = "88 91"), b.side(b.pokemon(2, "20")))
        }
        val match = Match(BOOK, { 0L }, { _, _ -> table.game })
        val tokens = List(2) { match.phone("join", null).cookie!! }
        match.chooseDecks(*tokens.toTypedArray())
        assertTrue(match.act("start"))
        table.play(0, "74")
        table.choose(0, "card:${table.inHand(0, "97")}", "card:${table.inHand(0, "100")}")
        val ask = json.decodeFromString<BoardView>(match.board()).asks.single()
        assertEquals(listOf("find:88" to null, "find:91" to null), ask.options.map { it.key to it.from })
        for (bad in listOf("find:97", "card:${table.side(0).discard.first()}", "find:88 find:91")) assertFalse(bad, match.act("answer ${ask.id} $bad"))
        assertTrue(match.act("answer ${ask.id} find:91"))
        assertTrue("91" in table.numbers(table.side(0).hand))
    }
}
