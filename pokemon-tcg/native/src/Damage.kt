package pokemon

const val COUNTER = 10
const val POISON_DAMAGE = 10
const val CONFUSION_DAMAGE = 20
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

fun reduced(damage: Int, defenders: Int) = maxOf(0, damage - DEFENDER * defenders)

fun canPay(cost: List<Energy>, attached: List<Energy>) = attached.size >= cost.size &&
    cost.filter { it != Energy.Colorless }.all { type -> attached.count { it == type } >= cost.count { it == type } }

fun waysToPay(count: Int, attached: List<Energy>): Set<List<Energy>> {
    val types = attached.toSortedSet()
    var ways = setOf(emptyList<Energy>())
    repeat(count) {
        ways = ways.flatMap { way ->
            types.filter { type -> way.count { it == type } < attached.count { it == type } }.map { (way + it).sorted() }
        }.toSet()
    }
    return ways
}
