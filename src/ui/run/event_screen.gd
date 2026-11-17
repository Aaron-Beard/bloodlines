extends Control
## an event: its text and one button per choice, then what the picked choice did
## a choice you can't pay for has its button off, and a risky one shows its chance
## once a choice is picked the buttons go and continue moves the run on to the next floor
## the layout lives in event_screen.tscn, each choice is an event_choice_button.tscn this fills in

const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const CHOICE_SCENE := preload("res://src/ui/run/event_choice_button.tscn")

## the baby and floor a run starts with when this scene is opened on its own with no event picked
const PLACEHOLDER_FORM_ID := &"golem_hatchling"
const PLACEHOLDER_FLOOR := 3

@onready var level_label: Label = %LevelLabel
@onready var gold_label: Label = %GoldLabel
@onready var title_label: Label = %TitleLabel
@onready var text_label: Label = %TextLabel
@onready var choices_box: VBoxContainer = %ChoicesBox
## what the picked choice did, hidden until one is picked
@onready var outcome_label: Label = %OutcomeLabel
@onready var continue_button: Button = %ContinueButton


## fills the screen from the picked event, starting a placeholder run first if there isn't one
func _ready() -> void:
	var run := RunState.current
	if run == null or run.picked == null or run.picked.kind != FloorOption.Kind.EVENT:
		_start_placeholder_run()
	var event := RunState.current.picked.event
	title_label.text = event.title
	text_label.text = event.text
	_refresh()


## a run with one baby standing at an event, only for opening this scene on its own
func _start_placeholder_run() -> void:
	var form := ContentLibrary.form(PLACEHOLDER_FORM_ID) as PlayerForm
	var skills := CombatUnit.fitted_skills(form.skill_pool)
	var party: Array[RunUnit] = [RunUnit.new(form, floori(form.bonus_pool() / 2.0), skills)]
	var run := RunState.new()
	run.start(party, randi())
	run.floor_number = PLACEHOLDER_FLOOR
	run.make_offer()
	for option in run.offer:
		if option.kind == FloorOption.Kind.EVENT:
			run.pick(option)
	RunState.current = run


## redraws the gold and the choices, or only continue once a choice is picked
func _refresh() -> void:
	var run := RunState.current
	level_label.text = "Level %d" % run.level
	gold_label.text = "Gold %d" % run.gold
	for child in choices_box.get_children():
		choices_box.remove_child(child)
		child.queue_free()
	continue_button.visible = run.picked.event_chosen
	if run.picked.event_chosen:
		return
	for choice in run.picked.event.choices:
		var button: Button = CHOICE_SCENE.instantiate()
		button.text = _choice_text(choice)
		button.disabled = not run.can_choose(choice)
		button.pressed.connect(_on_choice_pressed.bind(choice))
		choices_box.add_child(button)


## a choice's words, with its gold cost and its chance when it isn't a sure thing
func _choice_text(choice: EventChoice) -> String:
	var text := choice.text
	if choice.gold_cost > 0:
		text += "  (%d gold)" % choice.gold_cost
	if choice.success_chance < 1.0:
		text += "  (%d%% chance)" % roundi(choice.success_chance * 100.0)
	return text


## picks the choice and shows what happened
func _on_choice_pressed(choice: EventChoice) -> void:
	var lines := RunState.current.choose_event(choice)
	outcome_label.text = "\n".join(lines)
	outcome_label.visible = not lines.is_empty()
	_refresh()


## moves the run on and goes back to the floor screen, the last fight's lines aren't shown again
func _on_continue_pressed() -> void:
	RunState.current.last_result = null
	RunState.current.advance()
	get_tree().change_scene_to_file(FLOOR_SCENE)
