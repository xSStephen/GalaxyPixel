@tool
class_name PixelGenParams
extends Resource
## Everything needed to recreate one generated asset. Save it as a .tres to keep
## a preset; the same params always give the same pixels.

## Which generator these params are for (see PixelGenRegistry).
@export var generator_id: StringName
@export var random_seed: int = 0
## Size of the main body in pixels. Rings, disks and flares may make the frame bigger.
@export_range(12, 5000) var size_px: int = 100

## Palette in the generator's colour order. Empty = the generator's own default colours.
@export var colors: PackedColorArray
@export var dither := true

## Light position in 0..1 frame coordinates. Only used when custom_light is on;
## otherwise every layer keeps its own default.
@export var custom_light := false
@export var light := Vector2(0.39, 0.39)

## Rotation in radians. Only used when custom_rotation is on; otherwise every
## layer keeps its own default.
@export var custom_rotation := false
@export_range(0.0, 6.28) var rotation := 0.0

@export var hidden_layers: PackedStringArray

## Extra layers any planet can have: "halo" (atmosphere glow), "rings", "moons", "aurora" and "shield".
## Their colours come from the palette; they take no palette slots.
@export var extras: PackedStringArray

## Extra values applied last, keyed "Layer/uniform", e.g. {"Land/river_cutoff": 0.41}.
@export var overrides: Dictionary = {}

## How seeds turn into pixels. Bump CURRENT_FORMAT only when the same inputs
## are meant to give different output; old presets keep their own number.
##  0: PixelPlanets seeding. seed % 1000 picks one of 1000 noise patterns,
##     per-seed values come from Godot's global random generator.
##  1: PixelGenSeedStream. About 9,900 noise patterns per planet type, and every
##     per-seed value has its own stream.
const CURRENT_FORMAT := 1
## The default stays 0 forever: Godot leaves default values out of saved .tres
## files, so a preset made with format 1 must store "1" explicitly.
## make_params() sets CURRENT_FORMAT on new params.
@export var format_version: int = 0


# --- Tuning in the Inspector -----------------------------------------------
# Every tunable value of the generator (PixelGenerator.describe_params()) shows
# up in the Inspector as "Tuning/<Layer>/<uniform>", with its slider range and a
# revert arrow. Values are stored in `overrides`; only changed ones are kept.

const TUNING_PREFIX := "tuning/"


func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var gen := _generator()
	if gen == null:
		return props
	props.append({"name": "Tuning", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP, "hint_string": TUNING_PREFIX})
	for d in gen.describe_params():
		props.append({"name": TUNING_PREFIX + d.name, "type": d.type, "hint": d.hint,
			"hint_string": d.hint_string, "usage": PROPERTY_USAGE_EDITOR})
	return props


func _get(property: StringName) -> Variant:
	if not String(property).begins_with(TUNING_PREFIX):
		return null
	var key := String(property).trim_prefix(TUNING_PREFIX)
	return overrides.get(key, _tuning_default(key))


func _set(property: StringName, value: Variant) -> bool:
	if not String(property).begins_with(TUNING_PREFIX):
		return false
	var key := String(property).trim_prefix(TUNING_PREFIX)
	if value == _tuning_default(key):
		overrides.erase(key)
	else:
		overrides[key] = value
	emit_changed()
	return true


func _property_can_revert(property: StringName) -> bool:
	return String(property).begins_with(TUNING_PREFIX) and overrides.has(String(property).trim_prefix(TUNING_PREFIX))


func _property_get_revert(property: StringName) -> Variant:
	return _tuning_default(String(property).trim_prefix(TUNING_PREFIX))


func _generator() -> PixelGenerator:
	return PixelGenRegistry.find(generator_id) if generator_id != &"" else null


func _tuning_default(key: String) -> Variant:
	var gen := _generator()
	if gen:
		for d in gen.describe_params():
			if d.name == key:
				return d["default"]
	return null
