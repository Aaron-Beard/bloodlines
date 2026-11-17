extends Control
## the screen once a run is over: won or lost, how far it got, and a button back to team setup for a new run

const SETUP_SCENE := "res://src/ui/team_setup/team_setup.tscn"

@onready var title_label: Label = %TitleLabel
@onready var reached_label: Label = %ReachedLabel
@onready var level_label: Label = %LevelLabel


## fills the labels from the run that just ended
func _ready() -> void:
	var run := RunState.current
	if run == null:
		title_label.text = "No run"
		return
	title_label.text = "Run won" if run.won_run() else "Run lost"
	reached_label.text = "Reached act %d, floor %d" % [run.act, run.floor_number]
	level_label.text = "Level %d" % run.level


## drops the finished run and goes back to team setup to pick a new party
func _on_new_run_pressed() -> void:
	RunState.current = null
	get_tree().change_scene_to_file(SETUP_SCENE)
