package family

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import java.io.File
import kotlinx.serialization.json.*
import org.junit.Assert.*
import org.junit.Test

class BoardFlowTest {
    @Test fun recordPublicTransitionsForGodot() {
        val top = "AS AH KS KH QS QH JS JH TS TH 9S 9H 2C 3D 6S 7H 8D".split(" ")
        val table = FamilyTable({ 0 }, Holdem { top + (deck() - top.toSet()) })
        val steps = mutableListOf<String>()
        fun play(command: String) {
            steps.add(command + "\t" + table.board())
            assertTrue(command, table.act(command, table.revision))
        }
        val phones = List(6) { table.phone("join", null).cookie!! }
        for ((i, name) in listOf("Grandpa J\u00f6hn", "Dad", "Dad", "Maximilianna", "", "\u0416\u0430\u0441\u043c\u0438\u043d").withIndex()) {
            assertEquals(200, table.phone("name", phones[i], text = name).status)
        }
        play("setup:1000:5:10")
        play("deal")
        for (command in listOf("raise:4:45", "fold:5", "call:6", "call:1", "fold:2", "call:3",
            "flop", "bet:3:25", "call:4", "fold:6", "call:1", "turn", "check:3", "check:4",
            "check:1", "river", "allin:3", "call:4", "call:1")) play(command)
        assertFalse(table.board().contains("AS"))
        play("show1")
        val request = Json.parseToJsonElement(table.phone("status", phones.first()).body)
            .jsonObject.getValue("request").jsonPrimitive.int
        assertEquals(200, table.phone("show", phones.first(), 1, request).status)
        assertTrue(table.board().contains("AS"))
        for (command in listOf("end", "sitout:4", "refill:3", "deal", "fold:6", "fold:1", "fold:2", "fold:3", "end")) play(command)
        steps.add("close\t" + table.board())
        steps.add("done\t" + FamilyTable().board())
        val dir = File("../../build")
        dir.mkdirs()
        File(dir, "board-flow.txt").writeText(steps.joinToString("\n"))
        val matrix = QRCodeWriter().encode("http://127.0.0.1:8766/family/fixture/", BarcodeFormat.QR_CODE, 512, 512)
        File(dir, "board-qr.bin").writeBytes(ByteArray(512 * 512) { if (matrix[it % 512, it / 512]) 0 else -1 })
    }
}
