class_name Evolution
extends RefCounted
## a party unit becoming one of the next tier's forms of its line
## it keeps its hp fraction and its fruits, and its offense goes back to the new form's slider default
## every augment it carried goes to the run's storage, to be put back on from the party screen
## its skills are swapped for the first skills of the new form's pool, like a recruit


## the forms this unit can evolve into, empty at the end of its line
static func options(unit: RunUnit) -> Array[PlayerForm]:
	var found: Array[PlayerForm] = []
	for id in unit.form.evolves_into:
		var next := ContentLibrary.form(id) as PlayerForm
		assert(next != null, "%s evolves into %s, which isn't a player form" % [unit.form.id, id])
		found.append(next)
	return found


## true if this unit has at least one form to evolve into
static func can_evolve(unit: RunUnit) -> bool:
	return not unit.form.evolves_into.is_empty()


## turns the unit into the given form at the run's level
## a downed unit stays down, a unit that's up never drops below 1 hp
static func evolve(unit: RunUnit, form_id: StringName, run: RunState) -> void:
	assert(unit.form.evolves_into.has(form_id), "%s can't evolve into %s" % [unit.form.id, form_id])
	var next := ContentLibrary.form(form_id) as PlayerForm
	var fraction := float(unit.hp) / float(unit.max_hp_at(run.level))
	var skill_ids := unit.augments.keys()
	skill_ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for skill_id in skill_ids:
		run.augment_storage.append(unit.augments[skill_id])
	unit.augments.clear()
	unit.form = next
	unit.spent_offense = next.default_offense()
	unit.equipped.assign(CombatUnit.fitted_skills(next.skill_pool))
	if unit.hp <= 0:
		return
	var max_hp := unit.max_hp_at(run.level)
	unit.hp = clampi(CombatUnit.whole_hp_amount(max_hp * fraction), 1, max_hp)
