extends Control
## the screen after a won fight: shows the fight's lines, then lets you take or sell each offered augment
## taking an augment is three steps: pick the augment, pick the party unit, pick the skill it goes on
## selling skips the other steps and gives gold, and either way the screen then moves on to the floor screen
## the back button steps back one choice, and is hidden on the first step
## the layout lives in reward_screen.tscn, each choice is an augment_card.tscn this fills in

const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const CARD_SCENE := preload("res://src/ui/run/augment_card.tscn")

## the baby a run starts with when this scene is opened on its own with no run going
const PLACEHOLDER_FORM_ID := &"golem_hatchling"
const PLACEHOLDER_OFFER_SIZE := 3

enum Step { AUGMENT, UNIT, SKILL }

@onready var level_label: Label = %LevelLabel
@onready var gold_label: Label = %GoldLabel
## what the last fight did, hidden when there's nothing to show
@onready var last_result_label: Label = %LastResultLabel
@onready var step_title: Label = %StepTitle
@onready var choices_row: HFlowContainer = %ChoicesRow
@onready var back_button: Button = %BackButton

var _step: Step = Step.AUGMENT
var _augment: Augment = null
var _unit: RunUnit = null


## fills the screen from the run, starting a placeholder run first if there is no offer to show
func _ready() -> void:
	if RunState.current == null or RunState.current.augment_offer.is_empty():
		_start_placeholder_run()
	var run := RunState.current
	level_label.text = "Level %d" % run.level
	gold_label.text = "Gold %d" % run.gold
	last_result_label.visible = run.last_result != null and not run.last_result.lines().is_empty()
	if last_result_label.visible:
		last_result_label.text = "\n".join(run.last_result.lines())
	_show_step(Step.AUGMENT)


## a run with one baby and a few common augments on offer, only for opening this scene on its own
func _start_placeholder_run() -> void:
	if RunState.current == null:
		var form := ContentLibrary.form(PLACEHOLDER_FORM_ID) as PlayerForm
		var skills := CombatUnit.fitted_skills(form.skill_pool)
		var party: Array[RunUnit] = [RunUnit.new(form, floori(form.bonus_pool() / 2.0), skills)]
		RunState.current = RunState.new()
		RunState.current.start(party, randi())
	var commons := ContentLibrary.augments_of(Enums.AugmentRarity.COMMON)
	RunState.current.augment_offer.clear()
	for i in mini(PLACEHOLDER_OFFER_SIZE, commons.size()):
		RunState.current.augment_offer.append(commons[i])


## switches to a step and refills the row of choices for it
func _show_step(step: Step) -> void:
	_step = step
	back_button.visible = step != Step.AUGMENT
	for child in choices_row.get_children():
		choices_row.remove_child(child)
		child.queue_free()
	match step:
		Step.AUGMENT:
			_fill_augments()
		Step.UNIT:
			_fill_units()
		Step.SKILL:
			_fill_skills()


## one card per offered augment, with take and sell buttons
func _fill_augments() -> void:
	step_title.text = "Pick an augment"
	for augment in RunState.current.augment_offer:
		var card: PanelContainer = CARD_SCENE.instantiate()
		var rarity := "boss" if augment.boss_only else Augment.rarity_name(augment.rarity)
		card.get_node("%TitleLabel").text = augment.display_name
		card.get_node("%DetailsLabel").text = "%s\n%s" % [rarity, augment.describe()]
		var take: Button = card.get_node("%PrimaryButton")
		take.text = "Take"
		take.pressed.connect(_on_take_pressed.bind(augment))
		var sell: Button = card.get_node("%SecondaryButton")
		sell.text = "Sell for %d gold" % Rewards.decline_gold(augment)
		sell.visible = true
		sell.pressed.connect(_on_sell_pressed.bind(augment))
		choices_row.add_child(card)


## one card per party unit, with its hp
func _fill_units() -> void:
	var run := RunState.current
	step_title.text = "Pick a unit for %s" % _augment.display_name
	for unit in run.party:
		var card: PanelContainer = CARD_SCENE.instantiate()
		card.get_node("%TitleLabel").text = unit.form.display_name
		card.get_node("%DetailsLabel").text = "HP %d / %d" % [unit.hp, unit.max_hp_at(run.level)]
		var pick: Button = card.get_node("%PrimaryButton")
		pick.pressed.connect(_on_unit_pressed.bind(unit))
		choices_row.add_child(card)


## one card per skill in the unit's move pool and free skills that the augment fits, noting any augment it would replace
## hovering a card shows the skill's data
func _fill_skills() -> void:
	step_title.text = "Pick a skill on %s" % _unit.form.display_name
	for skill in _unit.augmentable_skills():
		if not _augment.fits(skill):
			continue
		var card: PanelContainer = CARD_SCENE.instantiate()
		card.get_node("%TitleLabel").text = skill.display_name
		card.tooltip_text = "
".join(SkillText.describe(skill))
		if _unit.augments.has(skill.id):
			card.get_node("%DetailsLabel").text = "replaces %s" % _unit.augments[skill.id].display_name
		var pick: Button = card.get_node("%PrimaryButton")
		pick.pressed.connect(_on_skill_pressed.bind(skill))
		choices_row.add_child(card)


## taking an augment moves on to picking which unit gets it
func _on_take_pressed(augment: Augment) -> void:
	_augment = augment
	_show_step(Step.UNIT)


## selling an augment gives its gold and leaves the screen
func _on_sell_pressed(augment: Augment) -> void:
	RunState.current.sell_augment(augment)
	_leave()


## the picked unit moves on to picking the skill
func _on_unit_pressed(unit: RunUnit) -> void:
	_unit = unit
	_show_step(Step.SKILL)


## the picked skill gets the augment and the screen is left
func _on_skill_pressed(skill: Skill) -> void:
	RunState.current.take_augment(_augment, _unit, skill.id)
	_leave()


## steps back one choice
func _on_back_pressed() -> void:
	_show_step(Step.UNIT if _step == Step.SKILL else Step.AUGMENT)


## moves the run on unless a recruit is still pending, then opens the floor screen
func _leave() -> void:
	var run := RunState.current
	if run.recruit_offer.is_empty():
		run.advance()
	get_tree().change_scene_to_file(FLOOR_SCENE)
