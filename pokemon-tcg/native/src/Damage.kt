package pokemon

const val COUNTER = 10
const val POISON_DAMAGE = 10
const val CONFUSION_DAMAGE = 20
const val DAMAGE_PER_ENERGY = 10
private const val PLUS_POWER = 10
private const val DEFENDER = 20
private const val RESISTANCE = 30
private const val HARDEN = 30

fun attackDamage(base: Int, attacker: CardDef, defender: CardDef, plusPowers: Int = 0, defenders: Int = 0,
                 shielded: Boolean = false, hardened: Boolean = false): Int {
    val afterWeakness = if (defender.weakness == attacker.type) base * 2 else base
    val afterResistance = if (defender.resistance == attacker.type) afterWeakness - RESISTANCE else afterWeakness
    if (shielded || afterResistance <= 0) return 0
    val dealt = reduced(afterResistance + PLUS_POWER * plusPowers, defenders)
    return if (hardened && dealt <= HARDEN) 0 else dealt
}

/** Half of the remaining HP, rounded up to whole counters. */
fun halfOf(left: Int) = (left + 2 * COUNTER - 1) / (2 * COUNTER) * COUNTER

/** With the Weakness and Resistance that [pokemon] has now, which an attack may have changed. */
fun CardDef.asIn(pokemon: InPlay) = copy(weakness = pokemon.weakness ?: weakness, resistance = pokemon.resistance ?: resistance)

fun reduced(damage: Int, defenders: Int) = maxOf(0, damage - DEFENDER * defenders)

fun spareDamage(rule: Damage.MorePerSpareEnergy, cost: List<Energy>, attached: List<EnergyCard>) =
    DAMAGE_PER_ENERGY * (attached.filter { it.type == rule.type }.sumOf { it.units } - cost.size).coerceIn(0, rule.most)

fun canPay(cost: List<Energy>, attached: List<EnergyCard>) = attached.sumOf { it.units } >= cost.size &&
    cost.filter { it != Energy.Colorless }.all { type -> attached.filter { it.type == type }.sumOf { it.units } >= cost.count { it == type } }

/** Every way to give up one card at a time until [cost] is covered. The last card may overpay, but no card comes after that. */
fun waysToPay(cost: Int, attached: List<EnergyCard>, worth: (EnergyCard) -> Int = { it.units }): Set<List<EnergyCard>> {
    val kinds = attached.toSortedSet()
    fun complete(way: List<EnergyCard>): Set<List<EnergyCard>> = if (way.sumOf(worth) >= cost) setOf(way)
        else kinds.filter { kind -> way.count { it == kind } < attached.count { it == kind } }.flatMap { complete((way + it).sorted()) }.toSet()
    return complete(emptyList())
}
