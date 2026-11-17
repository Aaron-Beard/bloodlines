class_name Rewards
extends RefCounted
## the rolls behind what a won fight gives: augment rarities, which augments, and fruits
## every roll goes through the run's rng, so the same seed always gives the same rewards


## one augment rarity, from two upgrade rolls: no hits is common, one is uncommon, two is rare
static func roll_rarity(level: int, rng: RandomNumberGenerator) -> Enums.AugmentRarity:
	var chance := Balance.AUGMENT_UPGRADE_BASE_CHANCE + level * Balance.AUGMENT_UPGRADE_CHANCE_PER_LEVEL
	var hits := 0
	for i in 2:
		if rng.randf() < chance:
			hits += 1
	return hits as Enums.AugmentRarity


## one random augment of a rarity, boss augments left out
## never one already in taken, unless every augment of that rarity is
static func roll_augment(rarity: Enums.AugmentRarity, rng: RandomNumberGenerator, taken: Array[Augment] = []) -> Augment:
	var choices := ContentLibrary.augments_of(rarity)
	assert(not choices.is_empty(), "there are no %s augments" % Augment.rarity_name(rarity))
	var fresh: Array[Augment] = []
	fresh.assign(choices.filter(func(augment: Augment) -> bool: return not taken.has(augment)))
	if fresh.is_empty():
		fresh = choices
	return fresh[rng.randi_range(0, fresh.size() - 1)]


## AUGMENT_CHOICES different boss augments, or every one of them if there aren't that many
static func roll_boss_augments(rng: RandomNumberGenerator) -> Array[Augment]:
	var left := ContentLibrary.boss_augments()
	var picked: Array[Augment] = []
	while picked.size() < Balance.AUGMENT_CHOICES and not left.is_empty():
		picked.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return picked


## one fruit, any stat with the same chance
static func roll_fruit(rng: RandomNumberGenerator) -> Enums.Stat:
	var stats := Enums.Stat.values()
	return stats[rng.randi_range(0, stats.size() - 1)]


## the gold an augment sells for instead of being put on
static func decline_gold(augment: Augment) -> int:
	if augment.boss_only:
		return Balance.BOSS_AUGMENT_DECLINE_GOLD
	return Balance.AUGMENT_DECLINE_GOLD[augment.rarity]


## a stat's name in words, like "speed"
static func stat_name(which: Enums.Stat) -> String:
	return Enums.Stat.keys()[which].to_lower()
