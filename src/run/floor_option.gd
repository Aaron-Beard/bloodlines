class_name FloorOption
extends RefCounted
## one choice on a floor: a fight, a rest, a merchant or an event
## a fight knows its enemies, their level and its own combat seed from the moment it's offered
## so the same run seed always offers the same fights, and picking one never rolls anything new

enum Kind { COMBAT, REST, MERCHANT, EVENT }
enum Milestone { NONE, MINIBOSS, BOSS }

var kind: Kind = Kind.COMBAT
var milestone: Milestone = Milestone.NONE

## the enemy team, front position first, empty for anything that isn't a fight
var enemies: Array[Form] = []
## the level every enemy in this fight is at
var enemy_level: int = 1
## how many of the enemies the card shows before you pick it
var shown: int = 0
## the seed the fight rolls with
var fight_seed: int = 0
## the fruits a win gives, rolled when the fight is offered
var fruits: Array[Enums.Stat] = []
## the rarity of each augment a win offers, empty for a milestone, which offers boss augments
var augment_rarities: Array[Enums.AugmentRarity] = []
## the merchant's stock, rolled when the floor is offered, null for anything that isn't a merchant
var merchant: Merchant = null
## the event, rolled when the floor is offered, null for anything that isn't an event
var event: RunEvent = null
## true once one of the event's choices has been picked, so it can't be picked twice
var event_chosen := false


## true for a fight, milestones included
func is_combat() -> bool:
	return kind == Kind.COMBAT


## the enemies the card shows, the first ones in the team
func shown_enemies() -> Array[Form]:
	return enemies.slice(0, shown)


## the enemy team as fresh units at full hp, ready for a fight
func make_enemy_units() -> Array[CombatUnit]:
	return EncounterBuilder.make_units(enemies, enemy_level, Enums.Side.ENEMY)


## everything needed to build this option again, content only by id
func to_dict() -> Dictionary:
	return {
		"kind": Kind.keys()[kind],
		"milestone": Milestone.keys()[milestone],
		"enemies": enemies.map(func(form: Form) -> String: return String(form.id)),
		"enemy_level": enemy_level,
		"shown": shown,
		"fight_seed": str(fight_seed),
		"fruits": fruits.map(func(which: Enums.Stat) -> String: return Enums.Stat.keys()[which]),
		"augment_rarities": augment_rarities.map(func(rarity: Enums.AugmentRarity) -> String:
			return Enums.AugmentRarity.keys()[rarity]),
		"merchant": merchant.to_dict() if merchant != null else null,
		"event": String(event.id) if event != null else "",
		"event_chosen": event_chosen,
	}


## builds an option back from to_dict()
static func from_dict(data: Dictionary) -> FloorOption:
	var option := FloorOption.new()
	option.kind = Kind[data["kind"]]
	option.milestone = Milestone[data["milestone"]]
	for id in data["enemies"]:
		option.enemies.append(ContentLibrary.form(StringName(id)))
	option.enemy_level = int(data["enemy_level"])
	option.shown = int(data["shown"])
	option.fight_seed = String(data["fight_seed"]).to_int()
	for stat_name in data.get("fruits", []):
		option.fruits.append(Enums.Stat[stat_name])
	for rarity_name in data.get("augment_rarities", []):
		option.augment_rarities.append(Enums.AugmentRarity[rarity_name])
	if data.get("merchant") != null:
		option.merchant = Merchant.from_dict(data["merchant"])
	var event_id := String(data.get("event", ""))
	if event_id != "":
		option.event = ContentLibrary.event(StringName(event_id))
	option.event_chosen = bool(data.get("event_chosen", false))
	return option
