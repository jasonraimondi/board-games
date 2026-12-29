package pokemon

sealed interface Damage {
    data object Printed : Damage
    data class PerHeads(val coins: Int) : Damage
    data object PerOwnCounter : Damage
    data object LessPerOwnCounter : Damage
    data object MorePerCounter : Damage
    data object MorePerEnergy : Damage
    data object HalfOfWhatIsLeft : Damage
    data class MoreOrHurtSelf(val amount: Int) : Damage
    /** More for each Energy of [type] beyond the cost, up to [most]. */
    data class MorePerSpareEnergy(val type: Energy, val most: Int) : Damage
}

sealed interface Effect {
    data class OnHeads(val effect: Effect) : Effect
    data class OnTails(val effect: Effect) : Effect
    data class EitherWay(val heads: Effect, val tails: Effect) : Effect
    data class Inflict(val condition: Condition) : Effect
    data object Poison : Effect
    data class HurtSelf(val amount: Int) : Effect
    data object Leech : Effect
    data object Recover : Effect
    data object Shield : Effect
    data object Lure : Effect
    data object ChangeWeakness : Effect
    data object ChangeResistance : Effect
    data class Last(val by: Lasting) : Effect
    data object SandAttack : Effect
    data class HurtBenches(val amount: Int) : Effect
}

class AttackDef(
    vararg val effects: Effect,
    val damage: Damage = Damage.Printed,
    val discard: Energy? = null,
    val discardAll: Boolean = false,
    val once: Boolean = false,
    val onlyAsleep: Boolean = false
)

private val poisonOnHeads = AttackDef(Effect.OnHeads(Effect.Poison))
private val paralyzeOnHeads = AttackDef(Effect.OnHeads(Effect.Inflict(Condition.Paralyzed)))
private val confuseOnHeads = AttackDef(Effect.OnHeads(Effect.Inflict(Condition.Confused)))
private val shieldOnHeads = AttackDef(Effect.OnHeads(Effect.Shield))
private val discardFire = AttackDef(discard = Energy.Fire)

val ATTACKS = mapOf(
    ("6" to "Bubblebeam") to paralyzeOnHeads,
    ("12" to "Lure") to AttackDef(Effect.Lure),
    ("12" to "Fire Blast") to discardFire,
    ("1" to "Confuse Ray") to confuseOnHeads,
    ("2" to "Hydro Pump") to AttackDef(damage = Damage.MorePerSpareEnergy(Energy.Water, 2)),
    ("3" to "Scrunch") to shieldOnHeads,
    ("3" to "Double-edge") to AttackDef(Effect.HurtSelf(80)),
    ("16" to "Thunder") to AttackDef(Effect.OnTails(Effect.HurtSelf(30))),
    ("16" to "Thunderbolt") to AttackDef(discardAll = true),
    ("17" to "Twineedle") to AttackDef(damage = Damage.PerHeads(2)),
    ("17" to "Poison Sting") to poisonOnHeads,
    ("20" to "Thundershock") to paralyzeOnHeads,
    ("20" to "Thunderpunch") to AttackDef(damage = Damage.MoreOrHurtSelf(10)),
    ("21" to "Electric Shock") to AttackDef(Effect.OnTails(Effect.HurtSelf(10))),
    ("23" to "Flamethrower") to discardFire,
    ("23" to "Take Down") to AttackDef(Effect.HurtSelf(30)),
    ("24" to "Flamethrower") to discardFire,
    ("30" to "Poisonpowder") to AttackDef(Effect.Poison),
    ("33" to "Stiffen") to shieldOnHeads,
    ("33" to "Poisonpowder") to poisonOnHeads,
    ("35" to "Flail") to AttackDef(damage = Damage.PerOwnCounter),
    ("44" to "Leech Seed") to AttackDef(Effect.Leech),
    ("46" to "Ember") to discardFire,
    ("55" to "Horn Hazard") to AttackDef(damage = Damage.PerHeads(1)),
    ("64" to "Recover") to AttackDef(Effect.Recover, discard = Energy.Water),
    ("64" to "Star Freeze") to paralyzeOnHeads,
    ("66" to "Bind") to paralyzeOnHeads,
    ("66" to "Poisonpowder") to AttackDef(Effect.Poison),
    ("68" to "Confuse Ray") to confuseOnHeads,
    ("69" to "Poison Sting") to poisonOnHeads,
    ("10" to "Psychic") to AttackDef(damage = Damage.MorePerEnergy),
    ("10" to "Barrier") to AttackDef(Effect.Last(Lasting.Barrier), discard = Energy.Psychic),
    ("27" to "Leek Slap") to AttackDef(damage = Damage.PerHeads(1), once = true),
    ("29" to "Hypnosis") to AttackDef(Effect.Inflict(Condition.Asleep)),
    ("29" to "Dream Eater") to AttackDef(onlyAsleep = true),
    ("31" to "Doubleslap") to AttackDef(damage = Damage.PerHeads(2)),
    ("31" to "Meditate") to AttackDef(damage = Damage.MorePerCounter),
    ("32" to "Recover") to AttackDef(Effect.Recover, discard = Energy.Psychic),
    ("34" to "Karate Chop") to AttackDef(damage = Damage.LessPerOwnCounter),
    ("34" to "Submission") to AttackDef(Effect.HurtSelf(20)),
    ("39" to "Conversion 1") to AttackDef(Effect.ChangeWeakness),
    ("39" to "Conversion 2") to AttackDef(Effect.ChangeResistance),
    ("40" to "Super Fang") to AttackDef(damage = Damage.HalfOfWhatIsLeft),
    ("42" to "Withdraw") to shieldOnHeads,
    ("43" to "Psyshock") to paralyzeOnHeads,
    ("48" to "Fury Attack") to AttackDef(damage = Damage.PerHeads(2)),
    ("49" to "Confuse Ray") to confuseOnHeads,
    ("50" to "Sleeping Gas") to AttackDef(Effect.OnHeads(Effect.Inflict(Condition.Asleep))),
    ("50" to "Destiny Bond") to AttackDef(Effect.Last(Lasting.DestinyBond), discard = Energy.Psychic),
    ("51" to "Foul Gas") to AttackDef(Effect.EitherWay(Effect.Poison, Effect.Inflict(Condition.Confused))),
    ("53" to "Thunder Wave") to paralyzeOnHeads,
    ("53" to "Selfdestruct") to AttackDef(Effect.HurtBenches(10), Effect.HurtSelf(40)),
    ("56" to "Harden") to AttackDef(Effect.Last(Lasting.Harden)),
    ("58" to "Thunder Jolt") to AttackDef(Effect.OnTails(Effect.HurtSelf(10))),
    ("62" to "Sand-attack") to AttackDef(Effect.SandAttack),
    ("63" to "Bubble") to paralyzeOnHeads,
    ("63" to "Withdraw") to shieldOnHeads
)
