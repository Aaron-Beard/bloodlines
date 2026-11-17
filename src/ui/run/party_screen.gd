extends Control
## the party screen, opened from the floor screen: order, offense/defense split and skills of each unit
## it also feeds the held fruits and applies the stored augments to the selected unit
## the selected unit is the one fruits and augments go to, the first unit until another is picked
## back returns to the floor screen
## the layout lives in party_screen.tscn, each unit is a party_unit_panel.tscn and each stored augment a stored_augment_row.tscn

const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const UNIT_PANEL_SCENE := preload("res://src/ui/run/party_unit_panel.tscn")
const STORED_ROW_SCENE := preload("res://src/ui/run/stored_augment_row.tscn")
const FRUIT_BUTTON_SCENE := preload("res://src/ui/run/fruit_button.tscn")

## the babies a run starts with when this scene is opened on its own with no run going
const PLACEHOLDER_FORM_IDS: Array[StringName] = [&"golem_hatchling", &"cat_hatchling"]

var selected_index: int = 0

@onready var level_label: Label = %LevelLabel
@onready var gold_label: Label = %GoldLabel
@onready var party_list: VBoxContainer = %PartyList
@onready var fruits_row: HBoxContainer = %FruitsRow
@onready var storage_list: VBoxContainer = %StorageList
@onready var no_fruits_label: Label = %NoFruitsLabel
@onready var no_augments_label: Label = %NoAugmentsLabel


## fills the screen from the run, starting a placeholder run first if there isn't one
func _ready() -> void:
	if RunState.current == null:
		_start_placeholder_run()
	_refresh()


## a run with two babies, a couple of fruits and one augment, only for opening this scene on its own
func _start_placeholder_run() -> void:
	var party: Array[RunUnit] = []
	for form_id in PLACEHOLDER_FORM_IDS:
		var form := ContentLibrary.form(form_id) as PlayerForm
		party.append(RunUnit.new(form, floori(form.bonus_pool() / 2.0), CombatUnit.fitted_skills(form.skill_pool)))
	RunState.current = RunState.new()
	RunState.current.start(party, randi())
	RunState.current.fruits_held = {Enums.Stat.SPEED: 2, Enums.Stat.ARMOR: 1}
	RunState.current.augment_storage.append(ContentLibrary.augments_of(Enums.AugmentRarity.COMMON)[0])


## redraws everything from the run
func _refresh() -> void:
	var run := RunState.current
	selected_index = clampi(selected_index, 0, run.party.size() - 1)
	level_label.text = "Level %d" % run.level
	gold_label.text = "Gold %d" % run.gold
	_clear(party_list)
	for i in run.party.size():
		var panel: PartyUnitPanel = UNIT_PANEL_SCENE.instantiate()
		party_list.add_child(panel)
		panel.setup(run.party[i], run.level, i, run.party.size(), i == selected_index)
		panel.move_requested.connect(_on_move_requested)
		panel.select_requested.connect(_on_select_requested)
	_fill_fruits()
	_fill_storage()


## one feed button per stat with fruits held
func _fill_fruits() -> void:
	var run := RunState.current
	_clear(fruits_row)
	for stat in run.fruits_held:
		if run.fruits_held[stat] <= 0:
			continue
		var button: Button = FRUIT_BUTTON_SCENE.instantiate()
		button.text = "Feed %s (x%d)" % [Rewards.stat_name(stat), run.fruits_held[stat]]
		button.pressed.connect(_on_feed_pressed.bind(stat))
		fruits_row.add_child(button)
	no_fruits_label.visible = fruits_row.get_child_count() == 0


## one row per stored augment, with the selected unit's free and pool skills it fits on
func _fill_storage() -> void:
	var run := RunState.current
	var unit := run.party[selected_index]
	_clear(storage_list)
	for augment in run.augment_storage:
		var row: PanelContainer = STORED_ROW_SCENE.instantiate()
		storage_list.add_child(row)
		row.get_node("%NameLabel").text = augment.display_name
		row.get_node("%DescribeLabel").text = augment.describe()
		var option: OptionButton = row.get_node("%SkillOption")
		for skill in unit.augmentable_skills():
			if augment.fits(skill):
				option.add_item(skill.display_name)
				option.set_item_tooltip(option.item_count - 1, "
".join(SkillText.describe(skill)))
				option.set_item_metadata(option.item_count - 1, skill.id)
		var apply: Button = row.get_node("%ApplyButton")
		apply.disabled = option.item_count == 0
		apply.pressed.connect(_on_apply_pressed.bind(augment, option))
	no_augments_label.visible = run.augment_storage.is_empty()


## empties a container, the old children are freed later
func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


## swaps a unit with its neighbour and redraws, the selection follows the unit it was on
func _on_move_requested(index: int, delta: int) -> void:
	RunState.current.move_unit(index, index + delta)
	if selected_index == index:
		selected_index = index + delta
	elif selected_index == index + delta:
		selected_index = index
	_refresh()


## fruits and augments go to this unit from now on
func _on_select_requested(index: int) -> void:
	selected_index = index
	_refresh()


## the selected unit eats one fruit of this stat
func _on_feed_pressed(stat: Enums.Stat) -> void:
	var run := RunState.current
	run.feed_fruit(run.party[selected_index], stat)
	_refresh()


## puts the stored augment on the skill picked in its row
func _on_apply_pressed(augment: Augment, option: OptionButton) -> void:
	if option.selected < 0:
		return
	var run := RunState.current
	run.apply_stored(augment, run.party[selected_index], option.get_item_metadata(option.selected))
	_refresh()


## back to the floor screen
func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(FLOOR_SCENE)
