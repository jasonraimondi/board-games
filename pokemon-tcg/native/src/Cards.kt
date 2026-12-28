package pokemon

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.*

val json = Json { encodeDefaults = true }

val UNBUILT_ATTACKS = setOf("Lure", "Stiffen", "Recover", "Twineedle", "Flail")
val UNBUILT_TRAINERS = setOf("Lass", "Energy Retrieval", "PlusPower", "Super Potion", "Bill", "Energy Removal",
    "Gust of Wind", "Potion", "Switch")
val DECKS = listOf("Overgrowth", "Brushfire")

enum class CardKind { Pokemon, Trainer, Energy }

@Serializable
data class AttackInfo(val name: String, val cost: List<Energy>, val damage: String, val text: String, val built: Boolean) {
    val base get() = damage.takeWhile(Char::isDigit).toIntOrNull() ?: 0
}

@Serializable
data class CardDef(
    val number: String,
    val name: String,
    val kind: CardKind,
    val stage: Int,
    val hp: Int,
    val type: Energy?,
    val evolvesFrom: String?,
    val attacks: List<AttackInfo>,
    val weakness: Energy?,
    val resistance: Energy?,
    val retreat: Int,
    val text: String,
    val built: Boolean
)

class CardBook(cardsJson: String, decksJson: String) {
    private val counts = Json.parseToJsonElement(decksJson).jsonArray.map { it.jsonObject }
        .filter { it.text("name") in DECKS }
        .associate { deck -> deck.text("name") to deck.objects("cards").map { it.text("number") to it.getValue("count").jsonPrimitive.int } }
    private val used = counts.values.flatten().map { it.first }.toSet()

    val cards: Map<String, CardDef> = Json.parseToJsonElement(cardsJson).jsonArray.map { it.jsonObject }
        .filter { it.text("number") in used }.map(::read).associateBy { it.number }

    fun deck(name: String): List<CardDef> =
        counts.getValue(name).flatMap { (number, count) -> List(count) { cards.getValue(number) } }

    private fun read(card: JsonObject): CardDef {
        val name = card.text("name")
        val kind = if (card.text("supertype") == "Pokémon") CardKind.Pokemon else CardKind.valueOf(card.text("supertype"))
        val subtypes = card["subtypes"]?.jsonArray.orEmpty().map { it.jsonPrimitive.content }
        return CardDef(
            number = card.text("number"),
            name = name,
            kind = kind,
            stage = if ("Stage 2" in subtypes) 2 else if ("Stage 1" in subtypes) 1 else 0,
            hp = card["hp"]?.jsonPrimitive?.int ?: 0,
            type = when (kind) {
                CardKind.Pokemon -> card.energies("types").single()
                CardKind.Energy -> Energy.valueOf(name.removeSuffix(" Energy"))
                CardKind.Trainer -> null
            },
            evolvesFrom = card["evolvesFrom"]?.jsonPrimitive?.content,
            attacks = card.objects("attacks").map {
                AttackInfo(it.text("name"), it.energies("cost"), it.text("damage"),
                    it["text"]?.jsonPrimitive?.content.orEmpty(), it.text("name") !in UNBUILT_ATTACKS)
            },
            weakness = card.objects("weaknesses").firstOrNull()?.let { Energy.valueOf(it.text("type")) },
            resistance = card.objects("resistances").firstOrNull()?.let { Energy.valueOf(it.text("type")) },
            retreat = card["convertedRetreatCost"]?.jsonPrimitive?.int ?: 0,
            text = card["rules"]?.jsonArray.orEmpty().joinToString(" ") { it.jsonPrimitive.content },
            built = name !in UNBUILT_TRAINERS
        )
    }

    private fun JsonObject.text(key: String) = getValue(key).jsonPrimitive.content
    private fun JsonObject.objects(key: String) = this[key]?.jsonArray.orEmpty().map { it.jsonObject }
    private fun JsonObject.energies(key: String) = getValue(key).jsonArray.map { Energy.valueOf(it.jsonPrimitive.content) }
}
