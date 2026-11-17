class_name EncounterBuilder
extends RefCounted
## builds the enemy team for one fight from the act's enemy pool
## a regular fight has as many enemies as the party, at the party's level
## a miniboss or boss fight is the one form alone, a few levels above the party
## how fights get put together is still placeholder, this keeps it all in one place


## the enemy forms for one fight, front position first
## enemies can repeat in a regular fight, every pick is its own roll
static func build(act: int, milestone: FloorOption.Milestone, party_size: int,
		rng: RandomNumberGenerator) -> Array[Form]:
	var pool := ContentLibrary.enemy_pool(act)
	assert(pool != null, "every act needs an enemy pool")
	var forms: Array[Form] = []
	match milestone:
		FloorOption.Milestone.MINIBOSS:
			forms.append(_pick(pool.minibosses, rng))
		FloorOption.Milestone.BOSS:
			forms.append(_pick(pool.bosses, rng))
		_:
			for i in enemy_count(party_size):
				forms.append(_pick(pool.regulars, rng))
	return forms


## how many enemies a regular fight has, never more than MAX_ENEMIES_PER_FIGHT or than fit on a team
static func enemy_count(party_size: int) -> int:
	var most := mini(Balance.MAX_ENEMIES_PER_FIGHT, Combat.POSITIONS_PER_TEAM)
	return clampi(party_size * Balance.ENEMIES_PER_PARTY_UNIT, 1, most)


## the level the enemies of a fight are at
static func enemy_level(party_level: int, milestone: FloorOption.Milestone) -> int:
	match milestone:
		FloorOption.Milestone.MINIBOSS:
			return party_level + Balance.MINIBOSS_LEVEL_BONUS
		FloorOption.Milestone.BOSS:
			return party_level + Balance.BOSS_LEVEL_BONUS
	return party_level


## turns enemy forms into units at full hp
## an enemy form has no bonus pool and all its skills are free
## a player species on the enemy side splits its pool evenly and equips the first skills in its pool
static func make_units(forms: Array[Form], level: int, side: Enums.Side) -> Array[CombatUnit]:
	var units: Array[CombatUnit] = []
	for form in forms:
		var skills: Array[Skill] = []
		var player_form := form as PlayerForm
		if player_form != null:
			skills = CombatUnit.fitted_skills(player_form.skill_pool)
		units.append(CombatUnit.new(form, level, side, floori(form.bonus_pool() / 2.0), skills))
	return units


## one form from a list, every form equally likely
static func _pick(forms: Array[Form], rng: RandomNumberGenerator) -> Form:
	assert(not forms.is_empty(), "an enemy pool list can't be empty")
	return forms[rng.randi_range(0, forms.size() - 1)]
