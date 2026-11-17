class_name RunEvent
extends Resource
## something that happens on a non-combat floor: some text and a few choices, saved as a .tres file
## the run keeps an event only by id

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var text: String = ""
@export var choices: Array[EventChoice] = []
