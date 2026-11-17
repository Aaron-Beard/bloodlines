class_name RunMap
extends RefCounted
## the floors of every act, in order, as plain data
## a floor is a regular fight, a non-combat floor (rest, merchant or event), or a miniboss or boss fight
## the map is linear: each floor only offers its own options, there's no path to see ahead of time
## floor numbers start at 1, acts start at 1

enum FloorKind { COMBAT, NON_COMBAT, MINIBOSS, BOSS }

const C := FloorKind.COMBAT
const N := FloorKind.NON_COMBAT

## one list per act, the floors in the order they're played
## only act 1 exists so far, later acts are expected to follow the same shape
const ACT_FLOORS: Array[Array] = [
	[C, C, N, C, C, N, FloorKind.MINIBOSS, C, C, N, C, C, N, FloorKind.BOSS],
]


## how many acts a run has
static func act_count() -> int:
	return ACT_FLOORS.size()


## how many floors an act has
static func floor_count(act: int) -> int:
	return ACT_FLOORS[act - 1].size()


## what kind of floor this is
static func kind_at(act: int, floor_number: int) -> FloorKind:
	return ACT_FLOORS[act - 1][floor_number - 1]


## true for any floor that's a fight, milestones included
static func is_combat_floor(act: int, floor_number: int) -> bool:
	return kind_at(act, floor_number) != FloorKind.NON_COMBAT


## the milestone on this floor, NONE on a regular fight or a non-combat floor
static func milestone_at(act: int, floor_number: int) -> FloorOption.Milestone:
	match kind_at(act, floor_number):
		FloorKind.MINIBOSS:
			return FloorOption.Milestone.MINIBOSS
		FloorKind.BOSS:
			return FloorOption.Milestone.BOSS
	return FloorOption.Milestone.NONE


## true if winning this floor's fight evolves the party, after every miniboss and boss
static func evolves_after(act: int, floor_number: int) -> bool:
	return milestone_at(act, floor_number) != FloorOption.Milestone.NONE


## true for the very last floor of the run
static func is_last_floor(act: int, floor_number: int) -> bool:
	return act == act_count() and floor_number == floor_count(act)
