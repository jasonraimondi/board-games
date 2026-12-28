package pokemon

const val POISON_DAMAGE = 10

fun attackDamage(base: Int, attacker: CardDef, defender: CardDef) =
    if (defender.weakness == attacker.type) base * 2 else base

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
