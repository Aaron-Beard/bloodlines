class_name EventChoice
extends Resource
## one button on an event: what it says, what it costs, and the outcome on success or failure

@export var text: String = ""
## gold paid up front, the choice can't be picked without it
@export var gold_cost: int = 0
## the chance the success outcome happens instead of the failure outcome, 1.0 always succeeds
@export_range(0.0, 1.0) var success_chance: float = 1.0
@export var success: EventOutcome
## only used when success_chance is below 1.0
@export var failure: EventOutcome
