class_name RunUnit
extends RefCounted
## one party member between fights
## this is the unit's own data for the whole run, a fight only ever gets a copy of it
## hp is the only thing a fight hands back, through take_result()

var form: PlayerForm
## how much of the bonus pool goes into offense, the rest goes to defense
var spent_offense: int = 0
## skills picked from the form's skill pool, at most EQUIPPED_SKILL_LIMIT
var equipped: Array[Skill] = []
## fruits eaten for each stat, a stat that isn't listed means 0
var fruits: Dictionary[Enums.Stat, int] = {}
var hp: int = 0
## augments by the id of the skill they're on, at most one per skill
## an augment stays with its skill when the skill is unequipped, and comes back when it's equipped again
var augments: Dictionary[StringName, Augment] = {}


## a new party member at full hp for the given level
func _init(unit_form: PlayerForm = null, offense_spent: int = 0, skills: Array[Skill] = [],
		level: int = Balance.RUN_STARTING_LEVEL) -> void:
	form = unit_form
	spent_offense = offense_spent
	equipped.assign(CombatUnit.fitted_skills(skills))
	if form != null:
		hp = max_hp_at(level)


## the fight's copy of this unit, with this unit's hp instead of full hp
## every augmented skill is a fresh copy made here, the shared skill files are never changed
func make_combat_unit(level: int) -> CombatUnit:
	var skills: Array[Skill] = []
	for skill in equipped:
		skills.append(augmented(skill))
	var unit := CombatUnit.new(form, level, Enums.Side.PLAYER, spent_offense, skills, fruits)
	for free in form.free_skills():
		if augments.has(free.id):
			unit.free_skill_swaps[free.id] = augmented(free)
	unit.hp = clampi(hp, 0, unit.max_hp())
	return unit


## the skill as this unit uses it in a fight, an augmented copy if there's an augment on it
func augmented(skill: Skill) -> Skill:
	var augment: Augment = augments.get(skill.id)
	return augment.apply_to(skill) if augment != null else skill


## every skill this unit could carry an augment on: its free skills, then its whole skill pool
func augmentable_skills() -> Array[Skill]:
	var skills := form.free_skills()
	skills.append_array(form.skill_pool)
	return skills


## the free skills, then the equipped ones, the skills this unit takes into a fight
func usable_skills() -> Array[Skill]:
	var skills := form.free_skills()
	skills.append_array(equipped)
	return skills


## one of this unit's skills by id, null if it doesn't have it
func find_skill(skill_id: StringName) -> Skill:
	for skill in augmentable_skills():
		if skill.id == skill_id:
			return skill
	return null


## puts an augment on one of this unit's skills, an augment already on it is lost
func set_augment(skill_id: StringName, augment: Augment) -> void:
	var skill := find_skill(skill_id)
	assert(skill != null, "%s doesn't have the skill %s" % [form.id, skill_id])
	assert(augment.fits(skill), "%s does nothing on %s" % [augment.id, skill_id])
	augments[skill_id] = augment


## swaps the equipped skills, each one has to be in the form's skill pool
func set_equipped(skills: Array[Skill]) -> void:
	assert(skills.size() <= Balance.EQUIPPED_SKILL_LIMIT, "too many skills equipped")
	assert(skills.all(func(skill: Skill) -> bool: return form.skill_pool.has(skill)),
		"only skills from the form's pool can be equipped")
	equipped.assign(skills)


## moves the split, missing hp stays the same so a bigger max hp goes straight onto hp
func set_offense(points: int, level: int) -> void:
	assert(points >= 0 and points <= form.bonus_pool(), "the split has to fit in the bonus pool")
	var missing := max_hp_at(level) - hp
	spent_offense = points
	_keep_missing_hp(missing, level)


## eats one fruit for a stat, missing hp stays the same
func eat_fruit(which: Enums.Stat, level: int) -> void:
	var missing := max_hp_at(level) - hp
	fruits[which] = fruits.get(which, 0) + 1
	_keep_missing_hp(missing, level)


## sets hp so it's the same amount below max hp as before, a downed unit stays down
func _keep_missing_hp(missing: int, level: int) -> void:
	if hp <= 0:
		return
	var max_hp := max_hp_at(level)
	hp = clampi(max_hp - missing, 1, max_hp)


## copies the hp back once a fight is over
func take_result(unit: CombatUnit) -> void:
	hp = unit.hp


## this unit's max hp at a level, with its current split and fruits
func max_hp_at(level: int) -> int:
	return CombatUnit.new(form, level, Enums.Side.PLAYER, spent_offense, equipped, fruits).max_hp()


## true while hp is above 0
func is_alive() -> bool:
	return hp > 0


## everything needed to build this unit again, content only by id
## fruits are saved by stat name, so the save still reads right if the enum ever grows
func to_dict() -> Dictionary:
	var fruit_counts := {}
	for which in fruits:
		fruit_counts[Enums.Stat.keys()[which]] = fruits[which]
	return {
		"form": String(form.id),
		"spent_offense": spent_offense,
		"equipped": equipped.map(func(skill: Skill) -> String: return String(skill.id)),
		"fruits": fruit_counts,
		"hp": hp,
		"augments": _augment_ids(),
	}


## the augments as skill id -> augment id, for saving
func _augment_ids() -> Dictionary:
	var ids := {}
	for skill_id in augments:
		ids[String(skill_id)] = String(augments[skill_id].id)
	return ids


## builds a unit back from to_dict()
static func from_dict(data: Dictionary) -> RunUnit:
	var unit := RunUnit.new()
	unit.form = ContentLibrary.form(StringName(data["form"]))
	unit.spent_offense = int(data["spent_offense"])
	for id in data["equipped"]:
		unit.equipped.append(ContentLibrary.skill(StringName(id)))
	for stat_name in data["fruits"]:
		unit.fruits[Enums.Stat[stat_name]] = int(data["fruits"][stat_name])
	unit.hp = int(data["hp"])
	var augment_ids: Dictionary = data.get("augments", {})
	for skill_id in augment_ids:
		unit.augments[StringName(skill_id)] = ContentLibrary.augment(StringName(augment_ids[skill_id]))
	return unit
