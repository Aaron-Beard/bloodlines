extends Control
## the merchant: its stock with prices, the heal, and taking augments off skills
## buying or removing redraws the screen, and leave moves the run on to the next floor
## an item you can't buy stays on the screen with its button off, a sold one says so
## the layout lives in merchant_screen.tscn, every item and every augment you can take off is an augment_card.tscn this fills in

const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const CARD_SCENE := preload("res://src/ui/run/augment_card.tscn")

## the baby, floor and gold a run starts with when this scene is opened on its own with no merchant picked
const PLACEHOLDER_FORM_ID := &"golem_hatchling"
const PLACEHOLDER_FLOOR := 3
const PLACEHOLDER_GOLD := 100

@onready var level_label: Label = %LevelLabel
@onready var gold_label: Label = %GoldLabel
@onready var party_label: Label = %PartyLabel
## what the last thing bought did, hidden until something is bought
@onready var message_label: Label = %MessageLabel
@onready var stock_row: HFlowContainer = %StockRow
@onready var removal_row: HFlowContainer = %RemovalRow
## shown instead of the removal row when no unit has an augment
@onready var no_removal_label: Label = %NoRemovalLabel


## fills the screen from the picked merchant, starting a placeholder run first if there isn't one
func _ready() -> void:
	var run := RunState.current
	if run == null or run.picked == null or run.picked.kind != FloorOption.Kind.MERCHANT:
		_start_placeholder_run()
	_refresh()


## a run with one baby standing at a merchant with some gold, only for opening this scene on its own
func _start_placeholder_run() -> void:
	var form := ContentLibrary.form(PLACEHOLDER_FORM_ID) as PlayerForm
	var skills := CombatUnit.fitted_skills(form.skill_pool)
	var party: Array[RunUnit] = [RunUnit.new(form, floori(form.bonus_pool() / 2.0), skills)]
	var run := RunState.new()
	run.start(party, randi())
	run.floor_number = PLACEHOLDER_FLOOR
	run.make_offer()
	run.gold = PLACEHOLDER_GOLD
	for option in run.offer:
		if option.kind == FloorOption.Kind.MERCHANT:
			run.pick(option)
	RunState.current = run


## redraws everything from the run
func _refresh() -> void:
	var run := RunState.current
	level_label.text = "Level %d" % run.level
	gold_label.text = "Gold %d" % run.gold
	var party_lines: Array[String] = []
	for unit in run.party:
		party_lines.append("%s   HP %d / %d" % [unit.form.display_name, unit.hp, unit.max_hp_at(run.level)])
	party_label.text = "\n".join(party_lines)
	_fill_stock()
	_fill_removals()


## one card per item for sale, with its price on the buy button
func _fill_stock() -> void:
	_clear(stock_row)
	var run := RunState.current
	for item in run.picked.merchant.items:
		var card: PanelContainer = CARD_SCENE.instantiate()
		card.get_node("%TitleLabel").text = Merchant.item_name(item)
		if item.kind == Merchant.Kind.AUGMENT:
			card.get_node("%DetailsLabel").text = item.augment.describe()
		var buy: Button = card.get_node("%PrimaryButton")
		buy.text = "Sold" if item.sold else "Buy for %d gold" % item.price
		buy.disabled = not Merchant.can_buy(item, run)
		buy.pressed.connect(_on_buy_pressed.bind(item))
		stock_row.add_child(card)


## one card per augment on a party unit's skill, with what it costs to take off
func _fill_removals() -> void:
	_clear(removal_row)
	var run := RunState.current
	for unit in run.party:
		for skill_id in unit.augments:
			var augment: Augment = unit.augments[skill_id]
			var skill := unit.find_skill(skill_id)
			var card: PanelContainer = CARD_SCENE.instantiate()
			card.get_node("%TitleLabel").text = "%s: %s" % [unit.form.display_name, skill.display_name if skill != null else String(skill_id)]
			card.get_node("%DetailsLabel").text = "%s\ngoes to storage" % augment.display_name
			var remove: Button = card.get_node("%PrimaryButton")
			remove.text = "Remove for %d gold" % Merchant.removal_price(augment)
			remove.disabled = not Merchant.can_remove(unit, skill_id, run)
			remove.pressed.connect(_on_remove_pressed.bind(unit, skill_id))
			removal_row.add_child(card)
	no_removal_label.visible = removal_row.get_child_count() == 0


## empties a row of cards
func _clear(row: Container) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


## buys the item and shows what it gave
func _on_buy_pressed(item: Merchant.Item) -> void:
	var run := RunState.current
	var result := run.picked.merchant.buy(item, run)
	message_label.text = "\n".join(result.lines()) if result != null else "Bought %s" % Merchant.item_name(item)
	message_label.visible = true
	_refresh()


## takes the augment off and shows where it went
func _on_remove_pressed(unit: RunUnit, skill_id: StringName) -> void:
	var run := RunState.current
	var augment: Augment = unit.augments[skill_id]
	run.picked.merchant.remove_augment(unit, skill_id, run)
	message_label.text = "%s is in storage" % augment.display_name
	message_label.visible = true
	_refresh()


## moves the run on and goes back to the floor screen, the last fight's lines aren't shown again
func _on_leave_pressed() -> void:
	RunState.current.last_result = null
	RunState.current.advance()
	get_tree().change_scene_to_file(FLOOR_SCENE)
