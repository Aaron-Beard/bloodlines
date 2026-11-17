class_name ContentLibrary
extends RefCounted
## every form, skill, augment, event and enemy pool by id, read from their content folders the first time anything asks
## the run only ever saves content by id, this is how it finds the content again

const FORMS_FOLDER := "res://content/forms"
const SKILLS_FOLDER := "res://content/skills"
const ENEMY_POOLS_FOLDER := "res://content/enemy_pools"
const AUGMENTS_FOLDER := "res://content/augments"
const EVENTS_FOLDER := "res://content/events"

static var _forms: Dictionary[StringName, Form] = {}
static var _skills: Dictionary[StringName, Skill] = {}
static var _augments: Dictionary[StringName, Augment] = {}
static var _events: Dictionary[StringName, RunEvent] = {}
## by act number
static var _enemy_pools: Dictionary[int, EnemyPool] = {}
static var _loaded := false


## the form with this id, null if there isn't one
static func form(id: StringName) -> Form:
	_load_all()
	return _forms.get(id)


## the skill with this id, null if there isn't one
static func skill(id: StringName) -> Skill:
	_load_all()
	return _skills.get(id)


## the augment with this id, null if there isn't one
static func augment(id: StringName) -> Augment:
	_load_all()
	return _augments.get(id)


## every augment of a rarity the rarity roll can give, boss augments left out, sorted by id
static func augments_of(rarity: Enums.AugmentRarity) -> Array[Augment]:
	return _sorted_augments().filter(func(found: Augment) -> bool:
		return found.rarity == rarity and not found.boss_only)


## every boss augment, sorted by id
static func boss_augments() -> Array[Augment]:
	return _sorted_augments().filter(func(found: Augment) -> bool: return found.boss_only)


## every augment, sorted by id so the same seed always offers the same ones
static func _sorted_augments() -> Array[Augment]:
	_load_all()
	var ids := _augments.keys()
	# sorted as text, sorting StringNames directly doesn't go by their letters
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var found: Array[Augment] = []
	for id in ids:
		found.append(_augments[id])
	return found


## the event with this id, null if there isn't one
static func event(id: StringName) -> RunEvent:
	_load_all()
	return _events.get(id)


## every event, sorted by id so the same seed always rolls the same ones
static func events() -> Array[RunEvent]:
	_load_all()
	var ids := _events.keys()
	# sorted as text, sorting StringNames directly doesn't go by their letters
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var found: Array[RunEvent] = []
	for id in ids:
		found.append(_events[id])
	return found


## the enemy pool for this act, null if there isn't one
static func enemy_pool(act: int) -> EnemyPool:
	_load_all()
	return _enemy_pools.get(act)


## every baby player form, sorted by id so the same seed always offers the same ones
static func babies() -> Array[PlayerForm]:
	_load_all()
	var found: Array[PlayerForm] = []
	var ids := _forms.keys()
	# sorted as text, sorting StringNames directly doesn't go by their letters
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id in ids:
		var player_form := _forms[id] as PlayerForm
		if player_form != null and player_form.tier == 0:
			found.append(player_form)
	return found


## reads every content folder once
static func _load_all() -> void:
	if _loaded:
		return
	_loaded = true
	for resource in _load_folder(FORMS_FOLDER):
		var loaded_form := resource as Form
		if loaded_form != null:
			_forms[loaded_form.id] = loaded_form
	for resource in _load_folder(SKILLS_FOLDER):
		var loaded_skill := resource as Skill
		if loaded_skill != null:
			_skills[loaded_skill.id] = loaded_skill
	for resource in _load_folder(AUGMENTS_FOLDER):
		var loaded_augment := resource as Augment
		if loaded_augment != null:
			_augments[loaded_augment.id] = loaded_augment
	for resource in _load_folder(EVENTS_FOLDER):
		var loaded_event := resource as RunEvent
		if loaded_event != null:
			_events[loaded_event.id] = loaded_event
	for resource in _load_folder(ENEMY_POOLS_FOLDER):
		var pool := resource as EnemyPool
		if pool != null:
			_enemy_pools[pool.act] = pool


## every resource in one folder
## list_directory still finds the files in an exported game, where they get renamed
static func _load_folder(folder: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".tres"):
			resources.append(load(folder.path_join(file)))
	return resources
