class_name Augment
extends Resource
## an upgrade for one skill of one unit, saved as a .tres file
## a unit keeps its augments by skill id, and every fight builds an augmented copy of the skill with apply_to()
## so the shared skill file is never changed, and the same skill on another unit stays as it was
## a stored augment is one the run is holding, waiting to be put on a skill

@export var id: StringName = &""
@export var display_name: String = ""
@export var rarity: Enums.AugmentRarity = Enums.AugmentRarity.COMMON

## a boss augment is only ever offered after a miniboss or boss fight, never by the rarity roll
@export var boss_only: bool = false

## multiplies the skill's base_power, for hits and heals alike
@export var power_mult: float = 1.0

## added to the skill's base_hit_chance, only does anything on an attack
@export var hit_chance_bonus: float = 0.0

## multiplies the skill's cooldown_mult, below 1.0 means a shorter cooldown
@export var cooldown_mult: float = 1.0

## true if this only fits attacks on enemies, like a rider that bleeds the target
@export var needs_attack: bool = false

## extra parts added after the skill's own, like a bleed on hit or a small heal on damage
@export var parts: Array[SkillPart] = []


## a copy of the skill with this augment on it, the skill passed in is never changed
## the copy's name gets a + so the fight shows which skills are augmented
func apply_to(skill: Skill) -> Skill:
	var copy: Skill = skill.duplicate(true)
	copy.display_name = skill.display_name + "+"
	copy.base_power = skill.base_power * power_mult
	copy.base_hit_chance = skill.base_hit_chance + hit_chance_bonus
	copy.cooldown_mult = skill.cooldown_mult * cooldown_mult
	var all_parts: Array[SkillPart] = []
	all_parts.assign(skill.parts)
	all_parts.append_array(parts)
	copy.parts = all_parts
	return copy


## true if this augment does something on the skill
## a power change needs a skill with power, a hit chance change or a rider needs an attack on enemies
func fits(skill: Skill) -> bool:
	var is_enemy_attack := skill.is_attack() and skill.reaches == Enums.Reaches.ENEMIES
	if (needs_attack or hit_chance_bonus != 0.0) and not is_enemy_attack:
		return false
	if power_mult != 1.0 and skill.base_power <= 0.0 and parts.is_empty() and cooldown_mult == 1.0:
		return false
	return true


## what the augment does in a few words, like "power x1.3, cooldown x0.9, bleed x1 for 2 turns on the target"
func describe() -> String:
	var bits: Array[String] = []
	if power_mult != 1.0:
		bits.append("power x%s" % snappedf(power_mult, 0.01))
	if hit_chance_bonus != 0.0:
		bits.append("hit chance %+d%%" % roundi(hit_chance_bonus * 100.0))
	if cooldown_mult != 1.0:
		bits.append("cooldown x%s" % snappedf(cooldown_mult, 0.01))
	for part in parts:
		var text := part.describe()
		if text != "":
			bits.append(text)
	return ", ".join(bits)


## a rarity's name in words, like "uncommon"
static func rarity_name(which: Enums.AugmentRarity) -> String:
	return Enums.AugmentRarity.keys()[which].to_lower()
