class_name EffectIcon
extends TextureRect
## one tiny icon for a buff, debuff, dot, hot or counter, sitting above a battlefield sprite
## the icons queue up left to right and wrap onto another row when they run out of width
## looks up an icon by effect id (in ICONS or assets/icons/<id>.png) and falls back to icon.svg
## hovering one shows the same icon next to the effect's description

## the art any effect uses when no specific icon is set yet
const PLACEHOLDER_ICON := preload("res://icon.svg")

## optional overrides mapping an effect id (like &"armor_up", &"bleed", &"hot", &"mark_prey",
## &"sudden_death") to any texture path; otherwise res://assets/icons/<id>.png is checked
## ids are Enums.StackType lowercased (accuracy_up, armor_down, bleed, burn, poison, hot, ...)
## plus any counter id a skill sets (mark_prey, sudden_death, ...)
const ICONS: Dictionary[StringName, String] = {}

## icons already looked up once, so rebuilding a row doesn't touch the disk again
static var _resolved: Dictionary[StringName, Texture2D] = {}


## the line the tooltip repeats next to the icon, like "armor up x2 (3)"
var description := ""


## picks the texture for effect_id (or placeholder) and stores the tooltip text
func setup(text: String, effect_id: StringName = &"") -> void:
	description = text
	texture = _icon_for(effect_id)
	tooltip_text = text
	mouse_filter = Control.MOUSE_FILTER_STOP


## checks ICONS, then assets/icons/<id>.png, falling back to the placeholder
static func _icon_for(effect_id: StringName) -> Texture2D:
	if effect_id == &"":
		return PLACEHOLDER_ICON
	if _resolved.has(effect_id):
		return _resolved[effect_id]
	var found := PLACEHOLDER_ICON
	var mapped: String = ICONS.get(effect_id, "")
	if mapped != "" and ResourceLoader.exists(mapped):
		found = load(mapped) as Texture2D
	else:
		var auto_path := "res://assets/icons/%s.png" % effect_id
		if ResourceLoader.exists(auto_path):
			found = load(auto_path) as Texture2D
	_resolved[effect_id] = found
	return found


## the tooltip: the same icon, then what the effect does
## godot wraps whatever this returns in the theme's TooltipPanel, so the background and
## padding come from ui_theme.tres and this only has to lay out the icon and the line
func _make_custom_tooltip(_for_text: String) -> Object:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"TooltipLabel"
	label.text = description
	row.add_child(label)
	return row
