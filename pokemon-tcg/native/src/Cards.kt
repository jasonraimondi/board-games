package pokemon

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.*

val json = Json { encodeDefaults = true }

val DECKS = listOf("Overgrowth", "Zap!", "Brushfire", "Blackout", "Haymaker", "Rain Dance", "Better Machamp", "Dazed and Confused",
    "Damage Swap", "Buzzapdos")

enum class CardKind { Pokemon, Trainer, Energy }

@Serializable
data class AttackInfo(val name: String, val cost: List<Energy>, val damage: String, val text: String, val built: Boolean) {
    val base get() = damage.takeWhile(Char::isDigit).toIntOrNull() ?: 0
}

@Serializable
data class PowerInfo(val name: String, val text: String)

@Serializable
data class CardDef(
    val number: String,
    val name: String,
    val kind: CardKind,
    val stage: Int,
    val hp: Int,
    val type: Energy?,
    val evolvesFrom: String?,
    val basic: String?,
    val power: PowerInfo?,
    val attacks: List<AttackInfo>,
    val weakness: Energy?,
    val resistance: Energy?,
    val retreat: Int,
    val text: String,
    val built: Boolean,
    val units: Int = 0
) {
    val energy get() = EnergyCard(type!!, units)
    val isBasicEnergy get() = kind == CardKind.Energy && units == 1
}

private const val DOUBLE = "Double "

class CardBook(cardsJson: String, decksJson: String) {
    private val counts = Json.parseToJsonElement(decksJson).jsonArray.map { it.jsonObject }
        .filter { it.text("name") in DECKS }
        .associate { deck -> deck.text("name") to deck.objects("cards").map { it.text("number") to it.getValue("count").jsonPrimitive.int } }
    private val used = counts.values.flatten().map { it.first }.toSet()

    private val printed = Json.parseToJsonElement(cardsJson).jsonArray.map { it.jsonObject }
    private val evolvesFrom = printed.associate { it.text("name") to it["evolvesFrom"]?.jsonPrimitive?.content }

    val cards: Map<String, CardDef> = printed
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
                CardKind.Energy -> Energy.valueOf(name.removePrefix(DOUBLE).removeSuffix(" Energy"))
                CardKind.Trainer -> null
            },
            evolvesFrom = evolvesFrom[name],
            basic = generateSequence(evolvesFrom[name]) { evolvesFrom[it] }.lastOrNull(),
            power = card.objects("abilities").firstOrNull()?.let { PowerInfo(it.text("name"), it.text("text")) },
            attacks = card.objects("attacks").map {
                val text = it["text"]?.jsonPrimitive?.content.orEmpty()
                AttackInfo(it.text("name"), it.energies("cost"), it.text("damage"), text,
                    built = text.isEmpty() || (card.text("number") to it.text("name")) in ATTACKS)
            },
            weakness = card.objects("weaknesses").firstOrNull()?.let { Energy.valueOf(it.text("type")) },
            resistance = card.objects("resistances").firstOrNull()?.let { Energy.valueOf(it.text("type")) },
            retreat = card["convertedRetreatCost"]?.jsonPrimitive?.int ?: 0,
            text = card["rules"]?.jsonArray.orEmpty().joinToString(" ") { it.jsonPrimitive.content },
            built = true,
            units = if (kind != CardKind.Energy) 0 else if (name.startsWith(DOUBLE)) 2 else 1
        )
    }

    private fun JsonObject.text(key: String) = getValue(key).jsonPrimitive.content
    private fun JsonObject.objects(key: String) = this[key]?.jsonArray.orEmpty().map { it.jsonObject }
    private fun JsonObject.energies(key: String) = getValue(key).jsonArray.map { Energy.valueOf(it.jsonPrimitive.content) }
}
