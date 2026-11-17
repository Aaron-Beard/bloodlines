class_name Merchant
extends RefCounted
## a merchant's stock for one visit: a few fruits, a few augments and a heal, each with a price
## its stock is rolled when the floor is offered, so the same seed always sells the same things
## fruits and augments sell once, the heal can be bought again as long as there's gold
## removing an augment from a skill costs its sell value and puts it in storage, to go on another skill

enum Kind { FRUIT, AUGMENT, HEAL }

## one thing for sale
class Item:
	extends RefCounted
	var kind: Kind = Kind.FRUIT
	## the stat a fruit raises, only for a fruit
	var fruit: Enums.Stat = Enums.Stat.ACCURACY
	## the augment it holds, only for an augment
	var augment: Augment = null
	var price: int = 0
	var sold := false

var items: Array[Item] = []


## a fresh stock: MERCHANT_FRUITS fruits, MERCHANT_AUGMENTS augments with rolled rarities, then the heal
static func stock(level: int, rng: RandomNumberGenerator) -> Merchant:
	var merchant := Merchant.new()
	for i in Balance.MERCHANT_FRUITS:
		var item := Item.new()
		item.kind = Kind.FRUIT
		item.fruit = Rewards.roll_fruit(rng)
		item.price = Balance.MERCHANT_FRUIT_PRICE
		merchant.items.append(item)
	var stocked: Array[Augment] = []
	for i in Balance.MERCHANT_AUGMENTS:
		var item := Item.new()
		item.kind = Kind.AUGMENT
		item.augment = Rewards.roll_augment(Rewards.roll_rarity(level, rng), rng, stocked)
		stocked.append(item.augment)
		item.price = Balance.MERCHANT_AUGMENT_PRICE[item.augment.rarity]
		merchant.items.append(item)
	var heal := Item.new()
	heal.kind = Kind.HEAL
	heal.price = Balance.MERCHANT_HEAL_PRICE
	merchant.items.append(heal)
	return merchant


## true if the item is still for sale and the run has the gold for it
static func can_buy(item: Item, run: RunState) -> bool:
	return not item.sold and run.gold >= item.price


## pays for an item and gives it: a fruit to the held fruits, an augment to storage, the heal to every unit
## returns what the heal did, or null for anything else
func buy(item: Item, run: RunState) -> FightResult:
	assert(items.has(item), "that item isn't in this merchant's stock")
	assert(can_buy(item, run), "that item is sold or too expensive")
	run.gold -= item.price
	match item.kind:
		Kind.FRUIT:
			item.sold = true
			run.fruits_held[item.fruit] = run.fruits_held.get(item.fruit, 0) + 1
		Kind.AUGMENT:
			item.sold = true
			run.augment_storage.append(item.augment)
		Kind.HEAL:
			return run.heal_party(Balance.MERCHANT_HEAL_MISSING_HP_PERCENT)
	return null


## what taking an augment off a skill costs, the same as selling it
static func removal_price(augment: Augment) -> int:
	return Rewards.decline_gold(augment)


## true if the unit has an augment on that skill and the run has the gold to take it off
static func can_remove(unit: RunUnit, skill_id: StringName, run: RunState) -> bool:
	return unit.augments.has(skill_id) and run.gold >= removal_price(unit.augments[skill_id])


## takes an augment off a unit's skill for its price and puts it in storage
func remove_augment(unit: RunUnit, skill_id: StringName, run: RunState) -> void:
	assert(run.party.has(unit), "only a party unit's augment can be removed")
	assert(can_remove(unit, skill_id, run), "no augment there, or not enough gold")
	var augment: Augment = unit.augments[skill_id]
	run.gold -= removal_price(augment)
	unit.augments.erase(skill_id)
	run.augment_storage.append(augment)


## a line for the screen, like "Fruit: speed" or "Augment: Heavy (uncommon)"
static func item_name(item: Item) -> String:
	match item.kind:
		Kind.FRUIT:
			return "Fruit: %s" % Rewards.stat_name(item.fruit)
		Kind.AUGMENT:
			return "Augment: %s (%s)" % [item.augment.display_name, Augment.rarity_name(item.augment.rarity)]
	return "Heal %d%% of missing HP" % roundi(Balance.MERCHANT_HEAL_MISSING_HP_PERCENT * 100.0)


## everything needed to build this stock again, content only by id
func to_dict() -> Array:
	return items.map(func(item: Item) -> Dictionary:
		return {
			"kind": Kind.keys()[item.kind],
			"fruit": Enums.Stat.keys()[item.fruit],
			"augment": String(item.augment.id) if item.augment != null else "",
			"price": item.price,
			"sold": item.sold,
		})


## builds a stock back from to_dict()
static func from_dict(data: Array) -> Merchant:
	var merchant := Merchant.new()
	for item_data in data:
		var item := Item.new()
		item.kind = Kind[item_data["kind"]]
		item.fruit = Enums.Stat[item_data["fruit"]]
		var augment_id := String(item_data["augment"])
		item.augment = ContentLibrary.augment(StringName(augment_id)) if augment_id != "" else null
		item.price = int(item_data["price"])
		item.sold = bool(item_data["sold"])
		merchant.items.append(item)
	return merchant
