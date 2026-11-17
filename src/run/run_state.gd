class_name RunState
extends RefCounted
## one whole run: the party, where it is on the map, its level and gold, and its own seeded rng
## every roll the run makes outside of a fight goes through rng, so the same seed gives the same run
## a fight's own rolls come from the seed its floor option was offered with
## content is only ever kept by id in to_dict(), so a run can be saved and loaded later
##
## the order on every floor: make_offer() -> pick() -> the fight, or rest() -> finish_fight() for a fight -> advance()
## a won fight leaves an augment offer, and take_augment() or sell_augment() has to come before advance()
## after one of the first won fights there's a recruit offer, and recruit() has to come before advance()
## so the next floor's fights are already built for the bigger party

## the run being played, null when no run is going
## static so it's still here after a scene swap
static var current: RunState = null

var party: Array[RunUnit] = []
## every party unit shares this level
var level: int = Balance.RUN_STARTING_LEVEL
var act: int = 1
var floor_number: int = 1
var gold: int = Balance.RUN_STARTING_GOLD
var fights_won: int = 0

## the babies you can pick one of to join the party, empty when there's nothing to recruit
var recruit_offer: Array[PlayerForm] = []

## the augments the last won fight offers, one goes on a skill or gets sold, empty when there's nothing to pick
var augment_offer: Array[Augment] = []
## fruits won and not eaten yet, by stat, fed to units from the party screen
var fruits_held: Dictionary[Enums.Stat, int] = {}
## augments held to put on later, these are the stored ones
var augment_storage: Array[Augment] = []
## true after a won miniboss or boss until every unit that can evolve has picked its new form
var evolution_pending := false

var seed_value: int = 0
var rng := RandomNumberGenerator.new()

## the current floor's options, and the one picked, null until something is picked
var offer: Array[FloorOption] = []
var picked: FloorOption = null

var lost := false
var won := false

## what the last fight or rest did to the party, for the next screen to show
## only for showing, never saved
var last_result: FightResult = null


## starts a new run on the first floor with this party, and offers the first floor's options
func start(new_party: Array[RunUnit], run_seed: int) -> void:
	party = new_party
	seed_value = run_seed
	rng.seed = run_seed
	level = Balance.RUN_STARTING_LEVEL
	act = 1
	floor_number = 1
	gold = Balance.RUN_STARTING_GOLD
	fights_won = 0
	recruit_offer.clear()
	augment_offer.clear()
	fruits_held.clear()
	augment_storage.clear()
	evolution_pending = false
	lost = false
	won = false
	make_offer()


## fills offer with the current floor's options
## a combat floor offers a few fights, a milestone floor only its one fight
## a non-combat floor offers a rest, a merchant with its stock rolled now, and an event rolled now
func make_offer() -> void:
	offer.clear()
	picked = null
	if not RunMap.is_combat_floor(act, floor_number):
		var rest_option := FloorOption.new()
		rest_option.kind = FloorOption.Kind.REST
		offer.append(rest_option)
		var merchant_option := FloorOption.new()
		merchant_option.kind = FloorOption.Kind.MERCHANT
		merchant_option.merchant = Merchant.stock(level, rng)
		offer.append(merchant_option)
		var event_option := FloorOption.new()
		event_option.kind = FloorOption.Kind.EVENT
		var events := ContentLibrary.events()
		event_option.event = events[rng.randi_range(0, events.size() - 1)]
		offer.append(event_option)
		return
	var milestone := RunMap.milestone_at(act, floor_number)
	var count := Balance.COMBAT_OPTIONS_PER_FLOOR
	if milestone != FloorOption.Milestone.NONE:
		count = Balance.MILESTONE_COMBAT_OPTIONS
	for i in count:
		var fight := FloorOption.new()
		fight.kind = FloorOption.Kind.COMBAT
		fight.milestone = milestone
		fight.enemies = EncounterBuilder.build(act, milestone, party.size(), rng)
		fight.enemy_level = EncounterBuilder.enemy_level(level, milestone)
		fight.shown = mini(Balance.PREVIEW_ENEMIES_SHOWN, fight.enemies.size())
		fight.fight_seed = rng.randi()
		for f in Balance.FRUITS_PER_COMBAT:
			fight.fruits.append(Rewards.roll_fruit(rng))
		if milestone == FloorOption.Milestone.NONE:
			for a in Balance.AUGMENT_CHOICES:
				fight.augment_rarities.append(Rewards.roll_rarity(level, rng))
		offer.append(fight)


## picks one of the current floor's options
func pick(option: FloorOption) -> void:
	assert(offer.has(option), "you can only pick from the current offer")
	picked = option


## the party as fresh fight units, in party order, each with its own hp
## keep this list, a fight moves downed units to the back of its own team
func make_player_units() -> Array[CombatUnit]:
	var units: Array[CombatUnit] = []
	for unit in party:
		units.append(unit.make_combat_unit(level))
	return units


## takes the party's hp back from a fight, units in the same order make_player_units() gave them
## a loss or a forfeit ends the run, a win heals and levels the party
## winning the last floor wins the run
func finish_fight(fight_won: bool, units: Array[CombatUnit]) -> FightResult:
	assert(picked != null and picked.is_combat(), "pick a fight first")
	for i in party.size():
		party[i].take_result(units[i])
	if not fight_won:
		lost = true
		last_result = FightResult.new()
		return last_result
	last_result = PostFight.apply(self)
	fights_won += 1
	if RunMap.is_last_floor(act, floor_number):
		won = true
		augment_offer.clear()
		evolution_pending = false
	elif fights_won <= Balance.RECRUIT_AFTER_FIRST_FIGHTS and party.size() < Combat.POSITIONS_PER_TEAM:
		_make_recruit_offer()
	return last_result


## draws RECRUIT_CHOICES different babies to pick from, never the same baby twice
## with no more babies than that, every baby is offered
func _make_recruit_offer() -> void:
	recruit_offer.clear()
	var left := ContentLibrary.babies()
	for i in mini(Balance.RECRUIT_CHOICES, left.size()):
		recruit_offer.append(left.pop_at(rng.randi_range(0, left.size() - 1)))


## the picked baby joins at the back of the party, at the party's level and full hp
## with an even split and the first skills in its pool
func recruit(form: PlayerForm) -> void:
	assert(recruit_offer.has(form), "you can only recruit from the current recruit offer")
	var skills := CombatUnit.fitted_skills(form.skill_pool)
	party.append(RunUnit.new(form, floori(form.bonus_pool() / 2.0), skills, level))
	recruit_offer.clear()


## puts one of the offered augments on a party unit's skill, the rest of the offer is gone
func take_augment(augment: Augment, unit: RunUnit, skill_id: StringName) -> void:
	assert(augment_offer.has(augment), "you can only take an augment from the current offer")
	assert(party.has(unit), "only a party unit can take an augment")
	unit.set_augment(skill_id, augment)
	augment_offer.clear()


## sells one of the offered augments for gold instead, the rest of the offer is gone
func sell_augment(augment: Augment) -> void:
	assert(augment_offer.has(augment), "you can only sell an augment from the current offer")
	gold += Rewards.decline_gold(augment)
	augment_offer.clear()


## puts a held augment, like a stored one, on a party unit's skill, and takes it out of storage
func apply_stored(augment: Augment, unit: RunUnit, skill_id: StringName) -> void:
	assert(augment_storage.has(augment), "that augment isn't in storage")
	assert(party.has(unit), "only a party unit can take an augment")
	unit.set_augment(skill_id, augment)
	augment_storage.erase(augment)


## feeds one held fruit to a party unit
func feed_fruit(unit: RunUnit, which: Enums.Stat) -> void:
	assert(fruits_held.get(which, 0) > 0, "no fruit of that stat is held")
	assert(party.has(unit), "only a party unit can eat a fruit")
	fruits_held[which] -= 1
	if fruits_held[which] == 0:
		fruits_held.erase(which)
	unit.eat_fruit(which, level)


## evolves the whole party at once, one form id per unit in party order
## a unit with nothing to evolve into gets an empty id and stays as it is
func evolve_party(form_ids: Array[StringName]) -> void:
	assert(evolution_pending, "there's no evolution to pick")
	assert(form_ids.size() == party.size(), "every unit needs a form id, empty for a unit that can't evolve")
	for i in party.size():
		assert(Evolution.can_evolve(party[i]) == (form_ids[i] != &""), "every unit that can evolve has to pick a form")
		if form_ids[i] != &"":
			Evolution.evolve(party[i], form_ids[i], self)
	evolution_pending = false


## moves a party unit to another position, 0 is the front, the others shift to make room
func move_unit(from: int, to: int) -> void:
	assert(from >= 0 and from < party.size() and to >= 0 and to < party.size(), "both positions have to be in the party")
	var unit: RunUnit = party.pop_at(from)
	party.insert(to, unit)


## the rest option: every unit heals part of its missing hp
func rest() -> FightResult:
	assert(picked != null and picked.kind == FloorOption.Kind.REST, "pick the rest first")
	last_result = heal_party(Balance.REST_MISSING_HP_HEAL_PERCENT)
	return last_result


## every unit heals this part of its missing hp, used by the rest, the merchant and events
func heal_party(percent: float) -> FightResult:
	var result := FightResult.new()
	result.level_before = level
	result.level_after = level
	for unit in party:
		var change := FightResult.UnitChange.new()
		change.name = unit.form.display_name
		change.hp_before = unit.hp
		var max_hp := unit.max_hp_at(level)
		change.max_hp_before = max_hp
		var missing := max_hp - unit.hp
		unit.hp += mini(CombatUnit.whole_hp_amount(missing * percent), missing)
		change.hp_after = unit.hp
		change.max_hp_after = max_hp
		result.units.append(change)
	return result


## true if the run has the gold an event choice costs
func can_choose(choice: EventChoice) -> bool:
	return gold >= choice.gold_cost


## picks one of the picked event's choices: pays its cost, rolls success, and applies the outcome
## returns the lines to show, the outcome's own text first
func choose_event(choice: EventChoice) -> Array[String]:
	assert(picked != null and picked.kind == FloorOption.Kind.EVENT, "pick the event first")
	assert(not picked.event_chosen, "an event's choice can only be picked once")
	assert(picked.event.choices.has(choice), "that choice isn't in this event")
	assert(can_choose(choice), "not enough gold for that choice")
	picked.event_chosen = true
	gold -= choice.gold_cost
	var outcome := choice.success
	if choice.success_chance < 1.0 and rng.randf() >= choice.success_chance:
		outcome = choice.failure
	if outcome == null:
		return []
	return apply_outcome(outcome)


## does everything an event outcome says, and returns the lines to show
func apply_outcome(outcome: EventOutcome) -> Array[String]:
	var lines: Array[String] = []
	if outcome.text != "":
		lines.append(outcome.text)
	if outcome.gold != 0:
		var gold_before := gold
		gold = maxi(0, gold + outcome.gold)
		lines.append("gold %+d" % (gold - gold_before))
	if outcome.lose_max_hp_percent > 0.0:
		for unit in party:
			if not unit.is_alive():
				continue
			var hp_before := unit.hp
			var loss := CombatUnit.whole_hp_amount(unit.max_hp_at(level) * outcome.lose_max_hp_percent)
			unit.hp = maxi(1, unit.hp - loss)
			lines.append("%s loses %d HP" % [unit.form.display_name, hp_before - unit.hp])
	if outcome.heal_missing_percent > 0.0:
		for change in heal_party(outcome.heal_missing_percent).units:
			lines.append("%s heals %d HP" % [change.name, change.hp_after - change.hp_before])
	for i in outcome.fruits:
		var which := Rewards.roll_fruit(rng)
		fruits_held[which] = fruits_held.get(which, 0) + 1
		lines.append("fruit: %s" % Rewards.stat_name(which))
	if outcome.augment_rarity >= 0:
		var augment := Rewards.roll_augment(outcome.augment_rarity as Enums.AugmentRarity, rng)
		augment_storage.append(augment)
		lines.append("Augment: %s (%s)" % [augment.display_name, Augment.rarity_name(augment.rarity)])
	return lines


## moves on to the next floor, or the next act's first floor, and offers its options
func advance() -> void:
	assert(not is_over(), "a run that's over doesn't move on")
	assert(recruit_offer.is_empty(), "recruit first, the next floor is built for the whole party")
	assert(augment_offer.is_empty(), "take or sell an augment first")
	assert(not evolution_pending, "evolve the party first")
	floor_number += 1
	if floor_number > RunMap.floor_count(act):
		act += 1
		floor_number = 1
	make_offer()


## true once the run is won or lost
func is_over() -> bool:
	return won or lost


## true if the run ended with the last floor beaten
func won_run() -> bool:
	return won


## everything needed to build this run again, content only by id
## numbers too big to fit a json number exactly are saved as text
func to_dict() -> Dictionary:
	return {
		"party": party.map(func(unit: RunUnit) -> Dictionary: return unit.to_dict()),
		"level": level,
		"act": act,
		"floor": floor_number,
		"gold": gold,
		"fights_won": fights_won,
		"recruit_offer": recruit_offer.map(func(form: PlayerForm) -> String: return String(form.id)),
		"augment_offer": augment_offer.map(func(augment: Augment) -> String: return String(augment.id)),
		"augment_storage": augment_storage.map(func(augment: Augment) -> String: return String(augment.id)),
		"fruits_held": _fruit_names(),
		"evolution_pending": evolution_pending,
		"seed": str(seed_value),
		"rng_state": str(rng.state),
		"offer": offer.map(func(option: FloorOption) -> Dictionary: return option.to_dict()),
		"picked": offer.find(picked),
		"lost": lost,
		"won": won,
	}


## the held fruits by stat name, so the save still reads right if the enum ever grows
func _fruit_names() -> Dictionary:
	var counts := {}
	for which in fruits_held:
		counts[Enums.Stat.keys()[which]] = fruits_held[which]
	return counts


## builds a run back from to_dict(), at the exact same point with the same rng
static func from_dict(data: Dictionary) -> RunState:
	var run := RunState.new()
	for unit_data in data["party"]:
		run.party.append(RunUnit.from_dict(unit_data))
	run.level = int(data["level"])
	run.act = int(data["act"])
	run.floor_number = int(data["floor"])
	run.gold = int(data["gold"])
	run.fights_won = int(data["fights_won"])
	for id in data["recruit_offer"]:
		run.recruit_offer.append(ContentLibrary.form(StringName(id)) as PlayerForm)
	for id in data.get("augment_offer", []):
		run.augment_offer.append(ContentLibrary.augment(StringName(id)))
	for id in data.get("augment_storage", []):
		run.augment_storage.append(ContentLibrary.augment(StringName(id)))
	var fruit_counts: Dictionary = data.get("fruits_held", {})
	for stat_name in fruit_counts:
		run.fruits_held[Enums.Stat[stat_name]] = int(fruit_counts[stat_name])
	run.evolution_pending = bool(data.get("evolution_pending", false))
	run.seed_value = String(data["seed"]).to_int()
	run.rng.seed = run.seed_value
	run.rng.state = String(data["rng_state"]).to_int()
	for option_data in data["offer"]:
		run.offer.append(FloorOption.from_dict(option_data))
	var picked_index := int(data["picked"])
	run.picked = run.offer[picked_index] if picked_index >= 0 else null
	run.lost = bool(data["lost"])
	run.won = bool(data["won"])
	return run
