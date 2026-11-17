class_name PostFight
extends RefCounted
## what happens to the party after a won fight, in this order:
## 1. each unit heals or revives, one branch per unit, never both
## 2. the party levels up, every unit keeps the same missing hp
## 3. after a miniboss or boss, the party is marked to evolve if any unit can, the evolution screen picks the forms
## 4. the augment offer, rolled from the rarities the fight showed, or boss augments after a milestone
## 5. the fight's fruits go to the run's held fruits
## 6. the win's gold goes to the run


## runs every step on the run's party and says what changed
static func apply(run: RunState) -> FightResult:
	var result := FightResult.new()
	result.won = true
	result.level_before = run.level
	for unit in run.party:
		var change := FightResult.UnitChange.new()
		change.name = unit.form.display_name
		change.hp_before = unit.hp
		change.max_hp_before = unit.max_hp_at(run.level)
		change.revived = not unit.is_alive()
		heal_or_revive(unit, run.level)
		result.units.append(change)
	level_up(run, Balance.LEVELS_PER_WON_FIGHT)
	result.level_after = run.level
	var milestone_won := RunMap.evolves_after(run.act, run.floor_number)
	run.evolution_pending = milestone_won and run.party.any(func(unit: RunUnit) -> bool: return Evolution.can_evolve(unit))
	for i in run.party.size():
		result.units[i].hp_after = run.party[i].hp
		result.units[i].max_hp_after = run.party[i].max_hp_at(run.level)
	offer_augments(run)
	for which in run.picked.fruits:
		run.fruits_held[which] = run.fruits_held.get(which, 0) + 1
	result.fruits.assign(run.picked.fruits)
	run.gold += Balance.FIGHT_WIN_GOLD
	result.gold = Balance.FIGHT_WIN_GOLD
	return result


## fills the run's augment offer for the picked fight
static func offer_augments(run: RunState) -> void:
	run.augment_offer.clear()
	if run.picked.milestone != FloorOption.Milestone.NONE:
		run.augment_offer.assign(Rewards.roll_boss_augments(run.rng))
		return
	for rarity in run.picked.augment_rarities:
		run.augment_offer.append(Rewards.roll_augment(rarity, run.rng, run.augment_offer))


## a unit that's still up heals part of its missing hp
## a unit that's down comes back at a smaller part of its max hp, and gets no heal that fight
## the heal branch comes first, and one if / else means no unit can ever get both
static func heal_or_revive(unit: RunUnit, level: int) -> void:
	var max_hp := unit.max_hp_at(level)
	if unit.is_alive():
		var missing := max_hp - unit.hp
		unit.hp += mini(CombatUnit.whole_hp_amount(missing * Balance.POST_COMBAT_MISSING_HP_HEAL_PERCENT), missing)
	else:
		var revive_to := max_hp * Balance.POST_COMBAT_MISSING_HP_HEAL_PERCENT * Balance.REVIVE_TO_HEAL_RATIO
		unit.hp = clampi(CombatUnit.whole_hp_amount(revive_to), 1, max_hp)


## raises the party's level, each unit's missing hp stays the same so the new max hp goes straight onto hp
static func level_up(run: RunState, levels: int) -> void:
	var missing: Array[int] = []
	for unit in run.party:
		missing.append(unit.max_hp_at(run.level) - unit.hp)
	run.level += levels
	for i in run.party.size():
		var max_hp := run.party[i].max_hp_at(run.level)
		run.party[i].hp = clampi(max_hp - missing[i], 1, max_hp)
