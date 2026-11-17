class_name FightResult
extends RefCounted
## what happened to the party after a fight or a rest, for the screens to show
## it's only ever read, nothing in the run depends on it

## one party member's hp before and after, and whether it came back from being down
class UnitChange:
	var name: String
	var hp_before: int
	var max_hp_before: int
	var hp_after: int
	var max_hp_after: int
	var revived: bool = false

var won: bool = false
var level_before: int = 0
var level_after: int = 0
var units: Array[UnitChange] = []
## the fruits the win gave, they go to the run's held fruits
var fruits: Array[Enums.Stat] = []
## the gold the win gave
var gold: int = 0


## the level line if the party leveled, then one line per unit, like "Golem Hatchling HP 12 / 25 -> 20 / 30"
func lines() -> Array[String]:
	var text: Array[String] = []
	if level_after > level_before:
		text.append("level %d -> %d" % [level_before, level_after])
	for change in units:
		var line := "%s HP %d / %d -> %d / %d" % [change.name, change.hp_before, change.max_hp_before, change.hp_after, change.max_hp_after]
		text.append(line + ", revived" if change.revived else line)
	if gold > 0:
		text.append("gold +%d" % gold)
	if not fruits.is_empty():
		text.append("fruits: " + ", ".join(fruits.map(func(which: Enums.Stat) -> String: return Rewards.stat_name(which))))
	return text
