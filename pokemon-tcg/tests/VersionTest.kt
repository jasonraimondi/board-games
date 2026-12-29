package pokemon

import java.io.File
import java.util.Random
import org.junit.Assert.*
import org.junit.Test

class VersionTest {
    private fun playedMatches(): Int {
        var hash = 0
        for (seed in 0 until 400L) {
            val game = Game(pairing(seed).map(BOOK::deck), Dice(seed))
            val random = Random(seed)
            var answers = 0
            hash = 31 * hash + game.state.fingerprint()
            while (game.state.result == null && answers++ < 300) {
                val ask = game.state.asks[random.nextInt(game.state.asks.size)]
                val keys = evenly(ask.options.map { it.key }, random)
                val most = minOf(ask.max, keys.size)
                val offered = if (ask.kind == Kind.Menu && keys.size > 1) keys - "end" else keys
                assertTrue(game.answer(ask.id, ask.player, offered.shuffled(random).take(ask.min + random.nextInt(most - ask.min + 1))))
                hash = 31 * hash + game.state.fingerprint()
            }
        }
        return hash
    }

    /** One line for each engine version: the number and the fingerprint of the same 400 matches. */
    @Test fun changedRulesHaveANewEngineVersion() {
        val file = File("../../tests/engine-versions.txt")
        val lines = file.readLines()
        val played = "$ENGINE_VERSION ${playedMatches()}"
        if (System.getenv("WRITE_SAMPLES") == "1" && lines.none { it.startsWith("$ENGINE_VERSION ") }) file.appendText("$played\n")
        assertEquals("The same matches now play differently, so old saves cannot be replayed. Raise ENGINE_VERSION in Save.kt, " +
            "then run: WRITE_SAMPLES=1 bash build.sh jvm --tests pokemon.VersionTest\n", file.readLines().last(), played)
    }
}
