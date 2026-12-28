package pokemon

sealed interface Damage {
    data object Printed : Damage
    data class PerHeads(val coins: Int) : Damage
    data object PerOwnCounter : Damage
}

sealed interface Effect {
    data class OnHeads(val effect: Effect) : Effect
    data class Inflict(val condition: Condition) : Effect
    data object Poison : Effect
    data class HurtSelf(val amount: Int) : Effect
    data object Leech : Effect
    data object Recover : Effect
    data object Shield : Effect
    data object Lure : Effect
}

class AttackDef(vararg val effects: Effect, val damage: Damage = Damage.Printed, val discard: Energy? = null)

private val poisonOnHeads = AttackDef(Effect.OnHeads(Effect.Poison))
private val paralyzeOnHeads = AttackDef(Effect.OnHeads(Effect.Inflict(Condition.Paralyzed)))
private val discardFire = AttackDef(discard = Energy.Fire)

val ATTACKS = mapOf(
    ("6" to "Bubblebeam") to paralyzeOnHeads,
    ("12" to "Lure") to AttackDef(Effect.Lure),
    ("12" to "Fire Blast") to discardFire,
    ("17" to "Twineedle") to AttackDef(damage = Damage.PerHeads(2)),
    ("17" to "Poison Sting") to poisonOnHeads,
    ("23" to "Flamethrower") to discardFire,
    ("23" to "Take Down") to AttackDef(Effect.HurtSelf(30)),
    ("24" to "Flamethrower") to discardFire,
    ("30" to "Poisonpowder") to AttackDef(Effect.Poison),
    ("33" to "Stiffen") to AttackDef(Effect.OnHeads(Effect.Shield)),
    ("33" to "Poisonpowder") to poisonOnHeads,
    ("35" to "Flail") to AttackDef(damage = Damage.PerOwnCounter),
    ("44" to "Leech Seed") to AttackDef(Effect.Leech),
    ("46" to "Ember") to discardFire,
    ("55" to "Horn Hazard") to AttackDef(damage = Damage.PerHeads(1)),
    ("64" to "Recover") to AttackDef(Effect.Recover, discard = Energy.Water),
    ("64" to "Star Freeze") to paralyzeOnHeads,
    ("66" to "Bind") to paralyzeOnHeads,
    ("66" to "Poisonpowder") to AttackDef(Effect.Poison),
    ("68" to "Confuse Ray") to AttackDef(Effect.OnHeads(Effect.Inflict(Condition.Confused))),
    ("69" to "Poison Sting") to poisonOnHeads
)
