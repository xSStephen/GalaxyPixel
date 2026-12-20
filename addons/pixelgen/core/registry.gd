@tool
class_name PixelGenRegistry
extends RefCounted
## Lists every available generator. Planet types are found by scanning
## PLANET_DEFS_DIR, so adding one is just adding a PixelGenPlanetDef there.

const PLANET_DEFS_DIR := "res://addons/pixelgen/planets/defs"
const GALAXY_STYLES_DIR := "res://addons/pixelgen/galaxy/styles"

## Planet groups in display order: group id -> name shown in pickers.
const PLANET_GROUPS := {
	&"worlds": "Worlds",
	&"barren": "Barren",
	&"giants": "Giants",
	&"small_bodies": "Small bodies",
	&"stars": "Stars",
	&"artificial": "Artificial",
	&"phenomena": "Phenomena",
}


## Generators of `category` sorted into PLANET_GROUPS: [[group id, name, generators], ...].
## Generators with an unknown group come last, under "Other".
static func grouped(category: StringName) -> Array:
	var out := []
	var placed := {}
	for g_id in PLANET_GROUPS:
		var members := of_category(category).filter(func(g: PixelGenerator) -> bool: return g.get_group() == g_id)
		if not members.is_empty():
			out.append([g_id, PLANET_GROUPS[g_id], members])
			for m in members:
				placed[m] = true
	var rest := of_category(category).filter(func(g: PixelGenerator) -> bool: return not placed.has(g))
	if not rest.is_empty():
		out.append([&"other", "Other", rest])
	return out


static var _generators: Array[PixelGenerator] = []


static func all() -> Array[PixelGenerator]:
	if _generators.is_empty():
		_load()
	return _generators


## Generators of one category (e.g. &"planet").
static func of_category(category: StringName) -> Array[PixelGenerator]:
	return all().filter(func(g: PixelGenerator) -> bool: return g.get_category() == category)


## Adds a generator that needs setting up first, e.g. PixelGenRecolor with its
## sprite library. Replaces one with the same id.
static func register(gen: PixelGenerator) -> void:
	all()
	for i in _generators.size():
		if _generators[i].get_id() == gen.get_id():
			_generators[i] = gen
			return
	_generators.append(gen)


static func find(id: StringName) -> PixelGenerator:
	for g in all():
		if g.get_id() == id:
			return g
	return null


static func _load() -> void:
	var defs: Array[PixelGenPlanetDef] = []
	# list_directory() also sees resources an export converted or remapped.
	for f in ResourceLoader.list_directory(PLANET_DEFS_DIR):
		if f.get_extension() in ["tres", "res"]:
			var def := load(PLANET_DEFS_DIR.path_join(f)) as PixelGenPlanetDef
			if def:
				defs.append(def)
	defs.sort_custom(func(a: PixelGenPlanetDef, b: PixelGenPlanetDef) -> bool: return a.sort_order < b.sort_order)
	for def in defs:
		_generators.append(PixelGenShaderPlanet.new(def))


## The built-in galaxy styles, in file-name order.
static func galaxy_styles() -> Array[PixelGenGalaxyStyle]:
	var styles: Array[PixelGenGalaxyStyle] = []
	var files := Array(ResourceLoader.list_directory(GALAXY_STYLES_DIR))
	files.sort()
	for f in files:
		if f.get_extension() in ["tres", "res"]:
			var style := load(GALAXY_STYLES_DIR.path_join(f)) as PixelGenGalaxyStyle
			if style:
				styles.append(style)
	return styles
