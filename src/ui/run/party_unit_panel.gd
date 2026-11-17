class_name PartyUnitPanel
extends PanelContainer
## one party member on the party screen: position, hp, move buttons, the offense/defense split, its free skills and its skills
## the slider and the skill cards change the unit right here and only redraw this panel
## moving the unit and picking it for fruits and augments go up to the screen as signals

signal move_requested(index: int, delta: int)
signal select_requested(index: int)

const SKILL_CARD_SCENE := preload("res://src/ui/team_setup/components/skill_card.tscn")

var unit: RunUnit
var level: int = 1
var index: int = 0

@onready var title_label: Label = %TitleLabel
@onready var hp_label: Label = %HpLabel
@onready var up_button: Button = %UpButton
@onready var down_button: Button = %DownButton
@onready var select_button: Button = %SelectButton
@onready var offense_slider: HSlider = %OffenseSlider
@onready var split_label: Label = %SplitLabel
@onready var stats_label: Label = %StatsLabel
@onready var skills_row: HFlowContainer = %SkillsRow
@onready var free_heading: Label = %FreeHeading
@onready var free_skills_row: HFlowContainer = %FreeSkillsRow
@onready var augments_label: Label = %AugmentsLabel
@onready var fruits_label: Label = %FruitsLabel


## fills the panel from a unit, its place in the party and whether it is the one fruits and augments go to
func setup(new_unit: RunUnit, new_level: int, new_index: int, party_size: int, is_selected: bool) -> void:
	unit = new_unit
	level = new_level
	index = new_index
	title_label.text = "%d. %s" % [index + 1, unit.form.display_name]
	up_button.disabled = index == 0
	down_button.disabled = index >= party_size - 1
	select_button.disabled = is_selected
	select_button.text = "Selected" if is_selected else "Select"
	offense_slider.max_value = unit.form.bonus_pool()
	offense_slider.step = 1
	offense_slider.set_value_no_signal(unit.spent_offense)
	_update_split()
	_fill_skills()
	_fill_free_skills()
	_update_augments()
	_update_fruits()


## one read-only card per free skill, with a heading above them, both hidden when the form has none
func _fill_free_skills() -> void:
	for child in free_skills_row.get_children():
		free_skills_row.remove_child(child)
		child.queue_free()
	var free := unit.form.free_skills()
	free_heading.visible = not free.is_empty()
	for skill in free:
		var card: SkillCard = SKILL_CARD_SCENE.instantiate()
		free_skills_row.add_child(card)
		card.setup(skill)
		card.set_selected(false)


## hp, the split text and the derived stats, they change together when the slider moves
func _update_split() -> void:
	hp_label.text = "HP %d / %d" % [unit.hp, unit.max_hp_at(level)]
	var offense := unit.spent_offense
	split_label.text = "offense %d / defense %d" % [offense, unit.form.bonus_pool() - offense]
	_update_stats()


## the derived stats at this level, read off a throwaway combat unit built the way a fight builds it
func _update_stats() -> void:
	var combat_unit := unit.make_combat_unit(level)
	var parts: Array[String] = []
	for stat in [Enums.Stat.ACCURACY, Enums.Stat.ARMOR, Enums.Stat.SPEED, Enums.Stat.DODGE, Enums.Stat.PEN, Enums.Stat.SHIELD]:
		parts.append("%s %.0f" % [Rewards.stat_name(stat), combat_unit.stat(stat)])
	parts.append("crit %d%%" % roundi(combat_unit.crit_chance() * 100.0))
	stats_label.text = "   ".join(parts)


## one skill card per skill in the form's pool, selected when it is equipped
func _fill_skills() -> void:
	for child in skills_row.get_children():
		skills_row.remove_child(child)
		child.queue_free()
	for skill in unit.form.skill_pool:
		var card: SkillCard = SKILL_CARD_SCENE.instantiate()
		skills_row.add_child(card)
		card.setup(skill)
		card.set_selected(unit.equipped.has(skill))
		card.selected.connect(_on_skill_clicked)


## the augment on each skill, or that there are none
func _update_augments() -> void:
	var lines: Array[String] = []
	for skill_id in unit.augments:
		var skill := unit.find_skill(skill_id)
		var skill_name := skill.display_name if skill != null else String(skill_id)
		lines.append("%s: %s" % [skill_name, unit.augments[skill_id].display_name])
	augments_label.text = "Augments: " + (", ".join(lines) if not lines.is_empty() else "no augments")


## the fruits eaten per stat, or that there are none
func _update_fruits() -> void:
	var parts: Array[String] = []
	for stat in unit.fruits:
		parts.append("%s %d" % [Rewards.stat_name(stat), unit.fruits[stat]])
	fruits_label.text = "Fruits eaten: " + (", ".join(parts) if not parts.is_empty() else "no fruits")


## moves the split and redraws only the hp and split text, so the drag keeps going
func _on_offense_changed(value: float) -> void:
	unit.set_offense(int(value), level)
	_update_split()


## switches a skill on or off, keeping pool order and the equipped limit
func _on_skill_clicked(card: SkillCard) -> void:
	var new_list: Array[Skill] = []
	for skill in unit.form.skill_pool:
		var on := unit.equipped.has(skill)
		if skill == card.skill:
			on = not on
		if on:
			new_list.append(skill)
	if new_list.size() > Balance.EQUIPPED_SKILL_LIMIT:
		return
	unit.set_equipped(new_list)
	for other: SkillCard in skills_row.get_children():
		other.set_selected(unit.equipped.has(other.skill))
	_update_split()


## asks the screen to move this unit up
func _on_up_pressed() -> void:
	move_requested.emit(index, -1)


## asks the screen to move this unit down
func _on_down_pressed() -> void:
	move_requested.emit(index, 1)


## asks the screen to make this the unit fruits and augments go to
func _on_select_pressed() -> void:
	select_requested.emit(index)
