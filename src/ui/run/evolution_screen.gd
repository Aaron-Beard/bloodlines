extends Control
## the screen after a won miniboss or boss: each party unit that can evolve picks one of its next forms
## every branch card shows the new form's name, affinities, offense/defense split and archetype, the confirm button waits until every unit has picked
## confirming evolves the whole party at once, then the reward screen comes next
## the layout lives in evolution_screen.tscn, each unit is an evolution_unit_row.tscn holding evolution_branch_card.tscn cards

const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const REWARD_SCENE := "res://src/ui/run/reward_screen.tscn"
const ROW_SCENE := preload("res://src/ui/run/evolution_unit_row.tscn")
const CARD_SCENE := preload("res://src/ui/run/evolution_branch_card.tscn")

## the baby a run starts with when this scene is opened on its own with no evolution to pick
const PLACEHOLDER_FORM_ID := &"golem_hatchling"
const PLACEHOLDER_LEVEL := 5

@onready var level_label: Label = %LevelLabel
## what the last fight did, hidden when there's nothing to show
@onready var last_result_label: Label = %LastResultLabel
@onready var unit_rows: VBoxContainer = %UnitRows
@onready var confirm_button: Button = %ConfirmButton

## the picked form id per party unit, empty while a unit that can evolve hasn't picked yet
var _picks: Array[StringName] = []


## fills one row per party unit, starting a placeholder run first if there is no evolution to pick
func _ready() -> void:
	if RunState.current == null or not RunState.current.evolution_pending:
		_start_placeholder_run()
	var run := RunState.current
	level_label.text = "Level %d" % run.level
	last_result_label.visible = run.last_result != null and not run.last_result.lines().is_empty()
	if last_result_label.visible:
		last_result_label.text = "\n".join(run.last_result.lines())
	_picks.clear()
	for unit in run.party:
		_picks.append(&"")
		_add_row(unit, _picks.size() - 1)
	_update_confirm()


## a run with one baby waiting to evolve, only for opening this scene on its own
func _start_placeholder_run() -> void:
	var form := ContentLibrary.form(PLACEHOLDER_FORM_ID) as PlayerForm
	var skills := CombatUnit.fitted_skills(form.skill_pool)
	var party: Array[RunUnit] = [RunUnit.new(form, form.default_offense(), skills, PLACEHOLDER_LEVEL)]
	RunState.current = RunState.new()
	RunState.current.start(party, randi())
	RunState.current.level = PLACEHOLDER_LEVEL
	RunState.current.evolution_pending = true


## one row for a unit: its name and hp, then a card per form it can become
func _add_row(unit: RunUnit, index: int) -> void:
	var run := RunState.current
	var row: PanelContainer = ROW_SCENE.instantiate()
	unit_rows.add_child(row)
	var options := Evolution.options(unit)
	var header := "%s  HP %d / %d" % [unit.form.display_name, unit.hp, unit.max_hp_at(run.level)]
	if options.is_empty():
		header += "  (nothing to evolve into)"
	row.get_node("%UnitLabel").text = header
	var branch_row: HBoxContainer = row.get_node("%BranchRow")
	var group := ButtonGroup.new()
	for form in options:
		var card: PanelContainer = CARD_SCENE.instantiate()
		branch_row.add_child(card)
		_fill_card(card, form)
		var pick_button: Button = card.get_node("%PickButton")
		pick_button.button_group = group
		pick_button.pressed.connect(_on_branch_picked.bind(index, form.id))


## the new form's picture and name, its attribute affinities, its offense/defense split and its archetype
func _fill_card(card: PanelContainer, form: PlayerForm) -> void:
	card.get_node("%Portrait").texture = form.image
	card.get_node("%TitleLabel").text = form.display_name
	var scalings: Array[String] = []
	for attribute in [Enums.Attribute.PAT, Enums.Attribute.FER, Enums.Attribute.INT]:
		var step: String = Enums.AttributeScaling.keys()[form.attribute_scaling_for(attribute)]
		scalings.append("%s %s" % [Enums.Attribute.keys()[attribute], step.to_lower()])
	card.get_node("%StatsLabel").text = "%s
offense %d / defense %d" % [
		", ".join(scalings), form.base_offense_points, form.base_defense_points]
	var archetype_label: Label = card.get_node("%ArchetypeLabel")
	archetype_label.text = form.archetype
	archetype_label.visible = not form.archetype.is_empty()


## remembers the unit's pick
func _on_branch_picked(index: int, form_id: StringName) -> void:
	_picks[index] = form_id
	_update_confirm()


## the confirm button only works once every unit that can evolve has picked
func _update_confirm() -> void:
	var run := RunState.current
	var all_picked := true
	for i in run.party.size():
		if Evolution.can_evolve(run.party[i]) and _picks[i] == &"":
			all_picked = false
	confirm_button.disabled = not all_picked


## evolves the party, then the rewards, or straight on when there's nothing to take
func _on_confirm_pressed() -> void:
	var run := RunState.current
	run.evolve_party(_picks)
	if not run.augment_offer.is_empty():
		get_tree().change_scene_to_file(REWARD_SCENE)
		return
	if run.recruit_offer.is_empty():
		run.advance()
	get_tree().change_scene_to_file(FLOOR_SCENE)
