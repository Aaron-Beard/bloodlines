extends Control
## the screen between fights: where the run is, the party's hp, and the current floor's options as cards
## picking a fight swaps to the fight screen, picking the rest heals right away and shows it in a popup
## picking the merchant or an event swaps to its own screen
## after one of the first fights the cards are babies to recruit instead, and picking one moves on to the next floor
## there's no map, each floor only ever shows its own options
## the party button opens the party screen, which comes back here
## the layout lives in floor_screen.tscn, each option is a floor_option_card.tscn this fills in

const FIGHT_SCENE := "res://src/ui/fight.tscn"
const PARTY_SCENE := "res://src/ui/run/party_screen.tscn"
const MERCHANT_SCENE := "res://src/ui/run/merchant_screen.tscn"
const EVENT_SCENE := "res://src/ui/run/event_screen.tscn"
const OPTION_CARD_SCENE := preload("res://src/ui/run/floor_option_card.tscn")

## the baby a run starts with when this scene is opened on its own with no run going
const PLACEHOLDER_FORM_ID := &"golem_hatchling"

@onready var floor_label: Label = %FloorLabel
@onready var level_label: Label = %LevelLabel
@onready var gold_label: Label = %GoldLabel
@onready var party_label: Label = %PartyLabel
## what the last fight or rest did, hidden when there's nothing to show
@onready var last_result_label: Label = %LastResultLabel
@onready var options_title: Label = %OptionsTitle
@onready var options_row: HFlowContainer = %OptionsRow
@onready var rest_popup: AcceptDialog = %RestPopup


## fills the screen from the run, starting a placeholder run first if there isn't one
func _ready() -> void:
	if RunState.current == null:
		_start_placeholder_run()
	_refresh()


## a run with one baby, only for opening this scene on its own
func _start_placeholder_run() -> void:
	var form := ContentLibrary.form(PLACEHOLDER_FORM_ID) as PlayerForm
	var skills := CombatUnit.fitted_skills(form.skill_pool)
	var party: Array[RunUnit] = [RunUnit.new(form, floori(form.bonus_pool() / 2.0), skills)]
	RunState.current = RunState.new()
	RunState.current.start(party, randi())


## redraws everything from the run
func _refresh() -> void:
	var run := RunState.current
	floor_label.text = "Act %d, floor %d" % [run.act, run.floor_number]
	level_label.text = "Level %d" % run.level
	gold_label.text = "Gold %d" % run.gold
	var party_lines: Array[String] = []
	for unit in run.party:
		party_lines.append("%s   HP %d / %d" % [unit.form.display_name, unit.hp, unit.max_hp_at(run.level)])
	party_label.text = "\n".join(party_lines)
	last_result_label.visible = run.last_result != null and not run.last_result.lines().is_empty()
	if last_result_label.visible:
		last_result_label.text = "Last fight\n" + "\n".join(run.last_result.lines())
	_fill_options()


## one card per option on the current floor, or one per baby while there's a recruit to pick
func _fill_options() -> void:
	for child in options_row.get_children():
		options_row.remove_child(child)
		child.queue_free()
	if not RunState.current.recruit_offer.is_empty():
		_fill_recruits()
		return
	options_title.text = "Pick where to go"
	for option in RunState.current.offer:
		var card: PanelContainer = OPTION_CARD_SCENE.instantiate()
		card.get_node("%TitleLabel").text = _title(option)
		card.get_node("%DetailsLabel").text = _details(option)
		var pick: Button = card.get_node("%PickButton")
		pick.pressed.connect(_on_option_pressed.bind(option))
		options_row.add_child(card)


## one card per baby you can recruit, with its points and skills
func _fill_recruits() -> void:
	var run := RunState.current
	options_title.text = "Pick a new party member"
	for form in run.recruit_offer:
		var card: PanelContainer = OPTION_CARD_SCENE.instantiate()
		card.get_node("%TitleLabel").text = form.display_name
		var skills := CombatUnit.fitted_skills(form.skill_pool)
		var skill_names := skills.map(func(skill: Skill) -> String: return skill.display_name)
		card.get_node("%DetailsLabel").text = "off %d / def %d\nLevel %d\n%s" % [
			form.base_offense_points, form.base_defense_points, run.level, ", ".join(skill_names)]
		var pick: Button = card.get_node("%PickButton")
		pick.pressed.connect(_on_recruit_pressed.bind(form))
		options_row.add_child(card)


## the baby joins and the run moves on to the next floor
func _on_recruit_pressed(form: PlayerForm) -> void:
	var run := RunState.current
	run.recruit(form)
	run.advance()
	_refresh()


## the card's heading
func _title(option: FloorOption) -> String:
	match option.kind:
		FloorOption.Kind.REST:
			return "Rest"
		FloorOption.Kind.MERCHANT:
			return "Merchant"
		FloorOption.Kind.EVENT:
			return "Event"
	match option.milestone:
		FloorOption.Milestone.MINIBOSS:
			return "Miniboss"
		FloorOption.Milestone.BOSS:
			return "Boss"
	return "Fight"


## what the card tells you before you pick it
## a fight only shows some of its enemies, the rest are question marks
func _details(option: FloorOption) -> String:
	if option.kind == FloorOption.Kind.REST:
		return "Heal %d%% of missing HP" % roundi(Balance.REST_MISSING_HP_HEAL_PERCENT * 100.0)
	if option.kind == FloorOption.Kind.MERCHANT:
		return "Fruits, augments and a heal for gold\nTake augments off skills"
	if option.kind == FloorOption.Kind.EVENT:
		return "Something happens"
	if not option.is_combat():
		return ""
	var names: Array[String] = []
	for form in option.shown_enemies():
		names.append(form.display_name)
	for i in option.enemies.size() - option.shown:
		names.append("?")
	var lines: Array[String] = ["Enemies: %s" % ", ".join(names), "Level %d" % option.enemy_level]
	if Balance.PREVIEW_SHOWS_FRUITS and not option.fruits.is_empty():
		lines.append("Fruits: " + ", ".join(option.fruits.map(func(which: Enums.Stat) -> String: return Rewards.stat_name(which))))
	if Balance.PREVIEW_SHOWS_AUGMENT_RARITIES:
		if option.milestone != FloorOption.Milestone.NONE:
			lines.append("Augments: boss")
		elif not option.augment_rarities.is_empty():
			lines.append("Augments: " + ", ".join(option.augment_rarities.map(func(rarity: Enums.AugmentRarity) -> String: return Augment.rarity_name(rarity))))
	return "\n".join(lines)


## the party screen, to set up the party before picking
func _on_party_pressed() -> void:
	get_tree().change_scene_to_file(PARTY_SCENE)


## a fight opens the fight screen, the merchant and events open theirs, the rest heals and shows the popup
func _on_option_pressed(option: FloorOption) -> void:
	var run := RunState.current
	run.pick(option)
	if option.is_combat():
		get_tree().change_scene_to_file(FIGHT_SCENE)
		return
	if option.kind == FloorOption.Kind.MERCHANT:
		get_tree().change_scene_to_file(MERCHANT_SCENE)
		return
	if option.kind == FloorOption.Kind.EVENT:
		get_tree().change_scene_to_file(EVENT_SCENE)
		return
	if option.kind == FloorOption.Kind.REST:
		var result := run.rest()
		rest_popup.dialog_text = "\n".join(result.lines())
		rest_popup.popup_centered()


## closing the rest popup moves on to the next floor
## the popup already showed the heal, so it isn't shown again on the next floor
func _on_rest_closed() -> void:
	var run := RunState.current
	if run.picked == null or run.picked.kind != FloorOption.Kind.REST:
		return
	run.last_result = null
	run.advance()
	_refresh()
