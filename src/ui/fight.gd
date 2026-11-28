extends Control
## the fight screen: the turn order along the top, your team on the left and the enemy on
## the right facing each other, and a dota style bar along the bottom with the hovered
## unit's card on the left and the acting unit's skills on the right
## the fight log and the status line live in a debug panel, opened and closed with `
## the screen only reads the fight and calls next_actor(), then act(), wait_turn() or auto_act(),
## it never does any combat math itself
## enemy turns always play by themselves
## with auto play off the fight stops on your unit's turn and its skill buttons show up on the right
## with auto play on your team picks for itself too
## in a run the teams come from the run instead, and the fight ends with continue (or forfeit) instead of a new fight

## placeholder teams: the three hatchlings against the three placeholder enemies, same as team setup starts on
## only used when this scene is opened on its own, coming from team setup uses the picks from there
const PLAYER_FORMS: Array[String] = ["golem_hatchling", "cat_hatchling", "snake_hatchling"]
const ENEMY_FORMS: Array[String] = ["goblin", "wolf", "slime"]

## how much of each unit's bonus pool goes to offense, same order as the forms above
## enemy forms have no bonus pool, so they spend nothing
const PLAYER_SPENT_OFFENSE: Array[int] = [3, 7, 5]
const ENEMY_SPENT_OFFENSE: Array[int] = [0, 0, 0]

## placeholder, starting level isn't settled yet
const DEMO_LEVEL := 5

const SETUP_SCENE := "res://src/ui/team_setup/team_setup.tscn"
const FLOOR_SCENE := "res://src/ui/run/floor_screen.tscn"
const RUN_END_SCENE := "res://src/ui/run/run_end_screen.tscn"
const REWARD_SCENE := "res://src/ui/run/reward_screen.tscn"
const EVOLUTION_SCENE := "res://src/ui/run/evolution_screen.tscn"

## the small scenes filled in once per unit, per turn order spot, per effect and per skill
const UNIT_SPRITE_SCENE := preload("res://src/ui/unit_sprite.tscn")
const TURN_CHIP_SCENE := preload("res://src/ui/turn_chip.tscn")
const SKILL_BUTTON_SCENE := preload("res://src/ui/skill_button.tscn")
const EFFECT_ICON_SCENE := preload("res://src/ui/effect_icon.tscn")

## settings menu item ids
const SETTINGS_AUTO := 0
const SETTINGS_NEW_FIGHT := 1
const SETTINGS_SETUP := 2
const SETTINGS_FORFEIT := 3

## sprite highlights, the turn chips still use the team colors
const CURRENT_BORDER_COLOR := Color(1.0, 0.85, 0.3)
const TARGET_BORDER_COLOR := Color(0.4, 1.0, 0.5)
const DEAD_TINT := Color(0.4, 0.4, 0.45, 1.0)
const PLAYER_COLOR := Color(0.18, 0.28, 0.45)
const ENEMY_COLOR := Color(0.45, 0.18, 0.18)

## fight log colors, demo polish only
const LOG_PLAYER_COLOR := Color(0.6, 0.78, 1.0)
const LOG_ENEMY_COLOR := Color(1.0, 0.62, 0.62)
const LOG_CRIT_COLOR := Color(1.0, 0.8, 0.3)
const LOG_DOWN_COLOR := Color(1.0, 0.35, 0.35)
const LOG_DOT_COLOR := Color(0.85, 0.6, 1.0)
const LOG_HEAL_COLOR := Color(0.55, 1.0, 0.55)
const LOG_MISS_COLOR := Color(0.65, 0.65, 0.65)
const LOG_EFFECT_COLOR := Color(1.0, 0.9, 0.6)

var fight: Combat
var seed_value: int

## true while the fight is stopped on your unit's turn
var waiting_for_player := false
## the CHOSEN skill you clicked, while you pick who it hits, null otherwise
var picking_target_for: Skill = null
## in a run, your units in party order, kept here since the fight moves downed units to the back of its team
var run_units: Array[CombatUnit] = []

## with auto play on your team picks for itself too
var auto_play := false
## the unit whose card the bottom left shows, null means the default one
var inspected_unit: CombatUnit = null
var debug_open := false
## the sprite each unit is drawn as, refilled with both rows, so hovering can move the odds
## above the right unit without rebuilding the field
var sprite_of: Dictionary[CombatUnit, Control] = {}
## the unit the odds panel is floating over while you aim, null when it's hidden
var odds_target: CombatUnit = null

## your team on the left, the enemy team on the right, both facing the middle
@onready var player_field: HBoxContainer = %PlayerField
@onready var enemy_field: HBoxContainer = %EnemyField
## who goes next, left to right
@onready var turn_order_row: HFlowContainer = %TurnOrderRow
@onready var settings_button: MenuButton = %SettingsButton
## seed and turn count, plus the fight log, both inside the debug panel
@onready var status_label: Label = %StatusLabel
@onready var fight_log: RichTextLabel = %FightLog
@onready var debug_panel: PanelContainer = %DebugPanel
## only for a run's fight, shown on the right once the fight is over
@onready var continue_button: Button = %ContinueButton
@onready var forfeit_confirm: ConfirmationDialog = %ForfeitConfirm
## the floating odds panel shown over the unit you're aiming at, outside its green border
@onready var odds_popup: PanelContainer = %OddsPopup
@onready var odds_popup_label: Label = %OddsPopupLabel
## its wait time is the seconds between actions that play by themselves
@onready var auto_timer: Timer = %AutoTimer

## the bottom left unit card
@onready var portrait: TextureRect = %Portrait
@onready var title_label: Label = %TitleLabel
@onready var hp_label: Label = %HpLabel
@onready var hp_bar: ProgressBar = %HpBar
@onready var shield_label: Label = %ShieldLabel
@onready var stats_label: Label = %StatsLabel

## the bottom right skill bar
@onready var skill_title: Label = %SkillTitle
@onready var skill_hint: Label = %SkillHint
@onready var skill_buttons: HFlowContainer = %SkillButtons
@onready var cancel_button: Button = %CancelButton


## starts the first fight, the screen itself is already laid out in the scene
## shows the settings for a quick fight or for a run's fight
func _ready() -> void:
	_setup_settings()
	continue_button.hide()
	continue_button.pressed.connect(_on_continue_pressed)
	cancel_button.pressed.connect(_on_cancel_pressed)
	_new_fight()


## the settings menu holds auto play and, depending on the screen, the quick fight
## buttons or forfeit
func _setup_settings() -> void:
	var popup := settings_button.get_popup()
	popup.clear()
	popup.add_check_item("Auto play", SETTINGS_AUTO)
	popup.add_separator()
	if _is_run_fight():
		popup.add_item("Forfeit", SETTINGS_FORFEIT)
	else:
		popup.add_item("New fight", SETTINGS_NEW_FIGHT)
		popup.add_item("Team setup", SETTINGS_SETUP)
	popup.id_pressed.connect(_on_settings_pressed)
	popup.about_to_popup.connect(_sync_auto_item)
	_sync_auto_item()


## keeps the check mark on auto play matching the screen
func _sync_auto_item() -> void:
	var popup := settings_button.get_popup()
	var index := popup.get_item_index(SETTINGS_AUTO)
	if index >= 0:
		popup.set_item_checked(index, auto_play)


func _on_settings_pressed(id: int) -> void:
	match id:
		SETTINGS_AUTO:
			_set_auto(not auto_play)
		SETTINGS_NEW_FIGHT:
			_new_fight()
		SETTINGS_SETUP:
			_on_setup_pressed()
		SETTINGS_FORFEIT:
			forfeit_confirm.popup_centered()


## true if this fight is the one picked on the run's current floor
func _is_run_fight() -> bool:
	var run := RunState.current
	return run != null and not run.is_over() and run.picked != null and run.picked.is_combat()


## back to team setup, which still has the picks
func _on_setup_pressed() -> void:
	get_tree().change_scene_to_file(SETUP_SCENE)


## starts a fresh fight on a new random seed, with the picks from team setup or else the placeholder teams
## clears the log and turns auto play off
func _new_fight() -> void:
	# the screen picks a random seed, but the fight itself only ever rolls with its own seeded rng
	seed_value = randi()
	var players: Array[CombatUnit]
	var enemies: Array[CombatUnit]
	if _is_run_fight():
		# a run's fight was rolled when the floor was offered, seed included
		seed_value = RunState.current.picked.fight_seed
		run_units = RunState.current.make_player_units()
		players = run_units.duplicate()
		enemies = RunState.current.picked.make_enemy_units()
	elif TeamSetup.player_forms.is_empty():
		players = _make_team(PLAYER_FORMS, PLAYER_SPENT_OFFENSE, [], Enums.Side.PLAYER)
		enemies = _make_team(ENEMY_FORMS, ENEMY_SPENT_OFFENSE, [], Enums.Side.ENEMY)
	else:
		players = _make_team(TeamSetup.player_forms, TeamSetup.player_spent_offense,
				TeamSetup.player_equipped, Enums.Side.PLAYER)
		enemies = _make_team(TeamSetup.enemy_forms, TeamSetup.enemy_spent_offense,
				TeamSetup.enemy_equipped, Enums.Side.ENEMY)
	fight = Combat.new(players, enemies, seed_value)

	waiting_for_player = false
	picking_target_for = null
	inspected_unit = null
	auto_play = false
	_sync_auto_item()
	continue_button.hide()
	fight_log.clear()
	fight_log.append_text("new fight, seed %d\n" % seed_value)
	auto_timer.start()
	_refresh()


## builds a team from form ids at the demo level, each unit with the offense it spent
## a player form equips the skills picked for it in team setup, or the first ones in its pool without picks
## an enemy form equips nothing, its fixed skills all come in free
func _make_team(form_ids: Array[String], spent_offense: Array[int], equipped: Array[Array],
		side: Enums.Side) -> Array[CombatUnit]:
	var team: Array[CombatUnit] = []
	for i in form_ids.size():
		var form: Form = load("res://content/forms/%s.tres" % form_ids[i])
		var skills: Array[Skill] = []
		var player_form := form as PlayerForm
		if i < equipped.size():
			skills.assign(equipped[i])
		elif player_form != null:
			skills = CombatUnit.fitted_skills(player_form.skill_pool)
		var unit := CombatUnit.new(form, DEMO_LEVEL, side, spent_offense[i], skills)
		team.append(unit)
	return team


## runs on the timer: either plays the turn for whoever is next, or stops and waits for you
func _play_next_turn() -> void:
	var actor := fight.next_actor()
	if actor == null:
		return
	if actor.side == Enums.Side.PLAYER and not auto_play:
		auto_timer.stop()
		waiting_for_player = true
		_refresh()
		return
	_show_action(fight.auto_act())


## adds an action's lines to the log and ends the turn on screen
## once the fight is over it writes the result and stops the timer, otherwise it restarts the timer if it was stopped
func _show_action(lines: Array[String]) -> void:
	for line in lines:
		fight_log.append_text(_colored(line) + "\n")
	# a blank line after every action so the log doesn't turn into one wall of text
	fight_log.append_text("\n")
	waiting_for_player = false
	picking_target_for = null
	if fight.is_over():
		auto_timer.stop()
		fight_log.append_text("[b]%s[/b]\n" % _result_text())
	elif auto_timer.is_stopped():
		auto_timer.start()
	_refresh()


## demo polish only: colors a fight log line by reading its words
## the "uses" line takes its team's color, the lines under it are colored by what happened
## combat still only hands over plain text, so this can be deleted without touching anything else
func _colored(line: String) -> String:
	var color := Color.WHITE
	var bold := false
	if not line.begins_with(" "):
		color = LOG_PLAYER_COLOR if line.begins_with("your") else LOG_ENEMY_COLOR
	elif line.contains("go down"):
		color = LOG_DOWN_COLOR
		bold = true
	elif line.contains("crit"):
		color = LOG_CRIT_COLOR
		bold = true
	elif line.contains("from dots"):
		color = LOG_DOT_COLOR
	elif line.contains("heals"):
		color = LOG_HEAL_COLOR
	elif line.contains("misses") or line.contains("blocks"):
		color = LOG_MISS_COLOR
	elif line.contains(" gets ") or line.contains("shield is now") or line.contains(" is now "):
		color = LOG_EFFECT_COLOR
	var text := "[color=#%s]%s[/color]" % [color.to_html(false), line]
	return "[b]%s[/b]" % text if bold else text


## turning auto play on while the fight is waiting on you plays that turn too
func _set_auto(on: bool) -> void:
	auto_play = on
	_sync_auto_item()
	if on and waiting_for_player:
		_show_action(fight.auto_act())


## a FIXED or SELF skill goes off right away, a CHOSEN one waits for you to click a target
func _on_skill_pressed(skill: Skill) -> void:
	if skill.picks_target():
		picking_target_for = skill
		_refresh()
	else:
		_show_action(fight.act(skill))


## a left click on a unit's sprite uses the skill you're picking a target for on that unit
func _on_sprite_input(event: InputEvent, unit: CombatUnit) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if picking_target_for != null and _is_pickable(unit):
			_show_action(fight.act(picking_target_for, unit))


## hovering a sprite puts that unit's card in the bottom left
func _on_sprite_hover(unit: CombatUnit, inside: bool) -> void:
	if inside:
		inspected_unit = unit
	elif inspected_unit == unit:
		inspected_unit = null
	_show_unit_info(_inspected_or_default())


## drops the skill you were picking a target for, back to the skill buttons
func _on_cancel_pressed() -> void:
	picking_target_for = null
	_refresh()


## your unit skips its turn
func _on_wait_pressed() -> void:
	_show_action(fight.wait_turn())


## true if this unit can be clicked as the target for the skill you're picking for
func _is_pickable(unit: CombatUnit) -> bool:
	return picking_target_for != null and fight.in_reach(fight.current_actor, picking_target_for).has(unit)


## hands the fight's result to the run, then on to the next floor, or the run end screen if that was the end
func _on_continue_pressed() -> void:
	_finish_run_fight(fight.winning_side() == Enums.Side.PLAYER)


## forfeiting counts as losing the fight, which ends the run
func _on_forfeit_confirmed() -> void:
	_finish_run_fight(false)


## stops the fight, tells the run how it went and swaps to whichever screen comes next
func _finish_run_fight(won: bool) -> void:
	auto_timer.stop()
	var run := RunState.current
	run.finish_fight(won, run_units)
	if run.is_over():
		get_tree().change_scene_to_file(RUN_END_SCENE)
		return
	# after a miniboss or boss the party evolves first, before the rewards
	if run.evolution_pending:
		get_tree().change_scene_to_file(EVOLUTION_SCENE)
		return
	# the reward screen takes the augment first and moves on itself
	if not run.augment_offer.is_empty():
		get_tree().change_scene_to_file(REWARD_SCENE)
		return
	# with a recruit to pick, the floor screen picks it first and moves on after
	if run.recruit_offer.is_empty():
		run.advance()
	get_tree().change_scene_to_file(FLOOR_SCENE)


## only called once the fight is over, so one side has always won
func _result_text() -> String:
	if fight.winning_side() == Enums.Side.PLAYER:
		return "your team wins"
	return "the enemy team wins"


## the ` key opens and closes the debug panel with the seed, turn count and fight log
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_QUOTELEFT:
		debug_open = not debug_open
		debug_panel.visible = debug_open
		accept_event()


## redraws both rows of sprites, the turn order, the bottom bar and the debug status line
func _refresh() -> void:
	sprite_of.clear()
	_fill_field(player_field, fight.player_team, true)
	_fill_field(enemy_field, fight.enemy_team, false)
	_fill_turn_order()
	_update_status()
	continue_button.visible = fight.is_over() and _is_run_fight()
	_show_unit_info(_inspected_or_default())
	_show_skills()


## one row of sprites, front nearest the middle so the teams face each other
## your team is built back to front, since its row hugs the middle from the left
## dead units are already at the back of the team, so they end up at the far side
func _fill_field(field: HBoxContainer, team: Array[CombatUnit], front_nearest_center: bool) -> void:
	for child in field.get_children():
		field.remove_child(child)
		child.queue_free()
	var ordered := team.duplicate()
	if front_nearest_center:
		ordered.reverse()
	for unit in ordered:
		var sprite := _make_sprite(unit)
		sprite_of[unit] = sprite
		field.add_child(sprite)


## one unit on the battlefield: its picture, a health bar, its effects and, while a skill is
## being aimed, the odds of that skill landing on it
## a target you can click and the unit whose turn it is get a border, and downed units fade out
func _make_sprite(unit: CombatUnit) -> Control:
	var sprite: Control = UNIT_SPRITE_SCENE.instantiate()

	# only the picture and health bar live inside the card, so the border never wraps the effects
	var card: PanelContainer = sprite.get_node("%Card")
	# every sprite shares the scene's style, so each one colors its own copy
	var style: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate()
	if _is_pickable(unit):
		style.set_border_width_all(3)
		style.border_color = TARGET_BORDER_COLOR
	elif unit == fight.current_actor:
		style.set_border_width_all(3)
		style.border_color = CURRENT_BORDER_COLOR
	card.add_theme_stylebox_override("panel", style)

	var texture: TextureRect = sprite.get_node("%Texture")
	texture.texture = unit.form.battle_picture()
	if not unit.is_alive():
		texture.modulate = DEAD_TINT

	var bar: ProgressBar = sprite.get_node("%HpBar")
	bar.max_value = unit.max_hp()
	bar.value = unit.hp

	# the effects ride above the picture, one tiny icon each, wrapping onto new rows
	# the row is as wide as the picture, so it can never push the teams apart
	var effects: HFlowContainer = sprite.get_node("%Effects")
	var effects_row: Control = sprite.get_node("%EffectsRow")
	if unit.is_alive():
		for entry in unit.effects.entries():
			var icon: EffectIcon = EFFECT_ICON_SCENE.instantiate()
			icon.setup(entry.text, entry.id)
			# an icon under the mouse counts as hovering this unit, so the card stays put
			icon.mouse_entered.connect(_on_sprite_hover.bind(unit, true))
			icon.mouse_exited.connect(_on_sprite_hover.bind(unit, false))
			effects.add_child(icon)
	effects_row.visible = effects.get_child_count() > 0

	# hovering shows this unit's card, clicking picks it while a CHOSEN skill is out
	sprite.tooltip_text = unit.form.display_name if unit.is_alive() else "%s, down" % unit.form.display_name
	sprite.mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_pickable(unit):
		sprite.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sprite.mouse_entered.connect(_on_sprite_hover.bind(unit, true))
	sprite.mouse_exited.connect(_on_sprite_hover.bind(unit, false))
	sprite.gui_input.connect(_on_sprite_input.bind(unit))
	return sprite


## one small chip per living unit, in the order they'll act
## each unit only shows its next turn, so it's always exact
func _fill_turn_order() -> void:
	for child in turn_order_row.get_children():
		turn_order_row.remove_child(child)
		child.queue_free()
	for unit in fight.scheduler.turn_order(fight.all_units()):
		var chip: PanelContainer = TURN_CHIP_SCENE.instantiate()
		# every chip shares the scene's style, so each one colors its own copy
		var style: StyleBoxFlat = chip.get_theme_stylebox("panel").duplicate()
		style.bg_color = PLAYER_COLOR if unit.side == Enums.Side.PLAYER else ENEMY_COLOR
		if unit == fight.current_actor:
			style.set_border_width_all(2)
			style.border_color = CURRENT_BORDER_COLOR
		chip.add_theme_stylebox_override("panel", style)
		# position instead of the name, so two of the same species on one team still look different
		var when := "now" if unit == fight.current_actor else "%d AV" % roundi(unit.av)
		var chip_label: Label = chip.get_node("%ChipLabel")
		chip_label.text = "pos %d\n%s" % [fight.position_of(unit), when]
		turn_order_row.add_child(chip)


## the unit the bottom left card shows when nothing is hovered:
## whoever on your side has the turn, then whoever last acted for you, then your front unit
func _default_inspect() -> CombatUnit:
	if fight == null:
		return null
	if fight.current_actor != null and fight.current_actor.side == Enums.Side.PLAYER:
		return fight.current_actor
	if fight.last_actor != null and fight.last_actor.side == Enums.Side.PLAYER:
		return fight.last_actor
	for unit in fight.player_team:
		if unit.is_alive():
			return unit
	if not fight.player_team.is_empty():
		return fight.player_team[0]
	return null


## the hovered unit while it's still in this fight, otherwise the default one
func _inspected_or_default() -> CombatUnit:
	if inspected_unit != null and fight != null and fight.all_units().has(inspected_unit):
		return inspected_unit
	return _default_inspect()


## the bottom left card: portrait, name, hp, shield and stats
## the unit's effects sit above its sprite instead, and so do the odds while you aim
func _show_unit_info(unit: CombatUnit) -> void:
	if unit == null:
		portrait.texture = null
		title_label.text = "no unit"
		hp_label.text = ""
		hp_bar.max_value = 1
		hp_bar.value = 0
		shield_label.text = ""
		stats_label.text = ""
		_update_sprite_odds(null)
		return
	portrait.texture = unit.form.image
	portrait.modulate = Color.WHITE if unit.is_alive() else DEAD_TINT
	var side_word := "your team" if unit.side == Enums.Side.PLAYER else "enemy team"
	title_label.text = "%s - %s" % [unit.form.display_name, side_word]
	if not unit.is_alive():
		title_label.text += " (down)"
	hp_label.text = "HP %d / %d" % [unit.hp, unit.max_hp()]
	hp_bar.max_value = unit.max_hp()
	hp_bar.value = unit.hp
	shield_label.text = _shield_text(unit) if unit.is_alive() else ""
	# stats stay decimals in combat, they only get rounded here for showing
	stats_label.text = "ARM %.0f   PEN %.0f   ACC %.0f   DOD %.0f   SPD %.0f" % [
		unit.stat(Enums.Stat.ARMOR), unit.stat(Enums.Stat.PEN),
		unit.stat(Enums.Stat.ACCURACY), unit.stat(Enums.Stat.DODGE),
		unit.stat(Enums.Stat.SPEED)]
	# the odds only float over the unit actually under the mouse, never the default one
	_update_sprite_odds(unit if unit == inspected_unit else null)


## while you aim a skill that rolls to hit, a small panel floats just above the unit under
## the mouse with the odds of that skill landing, so it never widens the green target border
func _update_sprite_odds(shown: CombatUnit) -> void:
	if shown == null or not _is_pickable(shown) or not picking_target_for.rolls_hit_chance():
		odds_target = null
		odds_popup.hide()
		return
	var sprite: Control = sprite_of.get(shown)
	if sprite == null or not is_instance_valid(sprite):
		odds_target = null
		odds_popup.hide()
		return
	odds_target = shown
	odds_popup_label.text = _odds_text(fight.current_actor, shown, picking_target_for)
	odds_popup.show()
	_place_odds_popup()


## puts the odds panel centered above the unit it's about to hit and inside the screen
## runs every frame while it's up, so it still lands right after a row is rebuilt
func _place_odds_popup() -> void:
	if odds_target == null:
		return
	var sprite: Control = sprite_of.get(odds_target)
	if sprite == null or not is_instance_valid(sprite):
		return
	odds_popup.reset_size()
	var rect := sprite.get_global_rect()
	var anchor := get_global_transform().affine_inverse() * rect.position
	var pos := Vector2(
		anchor.x + (rect.size.x - odds_popup.size.x) * 0.5,
		anchor.y - odds_popup.size.y - 4.0)
	pos.x = clampf(pos.x, 4.0, size.x - odds_popup.size.x - 4.0)
	pos.y = maxf(pos.y, 4.0)
	odds_popup.position = pos


func _process(_delta: float) -> void:
	if odds_popup.visible:
		_place_odds_popup()


## the bottom right skill bar, always for your unit whose turn it is
## hovering only changes the card on the left, so the buttons never move under the mouse
func _show_skills() -> void:
	for child in skill_buttons.get_children():
		skill_buttons.remove_child(child)
		child.queue_free()
	cancel_button.hide()
	if fight.is_over():
		skill_title.text = "fight over"
		skill_hint.hide()
		return
	if picking_target_for != null:
		skill_title.text = "pick a target for %s" % picking_target_for.display_name
		skill_hint.text = "click an outlined unit, or cancel"
		skill_hint.show()
		cancel_button.show()
		return
	var unit := _skills_unit()
	if unit == null:
		skill_title.text = "skills"
		skill_hint.hide()
		return
	skill_title.text = "skills - %s" % unit.form.display_name
	var can_act := waiting_for_player and unit == fight.current_actor
	var usable := fight.usable_skills(unit)
	if can_act and usable.is_empty():
		skill_hint.text = "nothing in reach, wait"
		skill_hint.show()
	elif not can_act:
		skill_hint.text = "waiting for your turn"
		skill_hint.show()
	else:
		skill_hint.hide()
	for skill in unit.skills():
		var button: Button = SKILL_BUTTON_SCENE.instantiate()
		button.text = skill.display_name
		button.tooltip_text = _skill_text(skill, unit)
		button.disabled = not can_act or not usable.has(skill)
		button.pressed.connect(_on_skill_pressed.bind(skill))
		skill_buttons.add_child(button)
	# wait sits in the scene before the skills, so it moves to the end of the row
	if can_act and usable.is_empty():
		var wait := Button.new()
		wait.text = "Wait"
		wait.pressed.connect(_on_wait_pressed)
		skill_buttons.add_child(wait)


## whose skills the bottom right shows: your current actor, then your last actor
func _skills_unit() -> CombatUnit:
	if waiting_for_player and fight.current_actor != null:
		return fight.current_actor
	if fight.last_actor != null and fight.last_actor.side == Enums.Side.PLAYER and fight.last_actor.is_alive():
		return fight.last_actor
	return _default_inspect()


## seed, turns and sudden death, only shown in the debug panel
func _update_status() -> void:
	status_label.text = "seed %d   turns %d" % [seed_value, fight.turns_taken]
	if fight.sudden_death_count > 0:
		status_label.text += "   sudden death %d" % fight.sudden_death_count


## everything shown when you hover a skill button:
## what SkillText says about it, then the odds against everyone in reach right now
func _skill_text(skill: Skill, user: CombatUnit) -> String:
	var lines := SkillText.describe(skill)
	# the odds against everyone this would reach if used right now
	if skill.rolls_hit_chance():
		for target in fight.in_reach(user, skill):
			lines.append("vs %s, position %d: %s" % [
				target.form.display_name, fight.position_of(target), _odds_text(user, target, skill)])
	return "\n".join(lines)


## hit, graze and miss chances from the double hit roll, plus a warning if a shield would take it
## "hit" here means a clean hit, both rolls landing
func _odds_text(user: CombatUnit, target: CombatUnit, skill: Skill) -> String:
	var p := Damage.final_hit_chance(user, target, skill, Damage.Mults.new())
	var text := "hit %d%%  graze %d%%  miss %d%%" % [
		roundi(p * p * 100.0), roundi(2.0 * p * (1.0 - p) * 100.0), roundi((1.0 - p) * (1.0 - p) * 100.0)]
	if target.shield_charges > 0:
		text += ", shield blocks it"
	return text


## shield charges out of capacity, plus the AV until the next charge when it isn't full
func _shield_text(unit: CombatUnit) -> String:
	var text := "shield %d / %d" % [unit.shield_charges, unit.shield_capacity()]
	if unit.shield_charges < unit.shield_capacity():
		text += ", next in %d AV" % roundi(unit.av_until_next_shield_charge())
	return text
