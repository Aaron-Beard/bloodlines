class_name EventOutcome
extends Resource
## what one side of an event choice does to the run, every field at its default does nothing
## heals and hp losses hit every party unit, gold, fruits and augments go to the run

## the line the event screen shows before what changed
@export_multiline var text: String = ""
## gold gained, or lost when below 0, the run's gold never goes below 0
@export var gold: int = 0
## the part of each unit's missing hp it heals, 0.25 heals a quarter
@export_range(0.0, 1.0) var heal_missing_percent: float = 0.0
## the part of each unit's max hp it loses, it never takes a unit below 1 hp
@export_range(0.0, 1.0) var lose_max_hp_percent: float = 0.0
## how many fruits the run gets, each one's stat rolled
@export var fruits: int = 0
## the rarity of an augment that goes to storage, -1 for none
@export_range(-1, 2) var augment_rarity: int = -1
