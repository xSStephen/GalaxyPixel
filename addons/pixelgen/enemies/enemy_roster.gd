@tool
class_name PixelGenEnemyRoster
extends Resource
## One planet's enemies, the way Arkerion uses them: 5 regular designs (one per
## roster role: grunt, spreader, tank, threat, spice), 4 elites and 1 mini-boss,
## all recoloured to one accent hue. Design ids come from a PixelGenSpriteLibrary.
## Saved as "<name>.roster.tres" next to the exported sheets, so it can be made again.
## Never change these defaults: saved rosters leave default values out.

const REGULAR_COUNT := 5
const ELITE_COUNT := 4

## Regular designs in role order (PixelGenSpriteLibrary.ROLES).
@export var regular: PackedStringArray
@export var elite: PackedStringArray
@export var mini_boss := ""
## false = keep the designs' own colours.
@export var recolor := true
## Accent hue every design is turned to (0..1).
@export_range(0.0, 1.0) var hue := 0.58
@export_range(0.0, 1.0) var body_tint := 0.15
@export_range(0.0, 2.0) var saturation := 1.0
@export_range(0.0, 2.0) var brightness := 1.0
## 0 = accents keep their differences; 1 = every accent on `hue` (see PixelGenRecolor).
@export_range(0.0, 1.0) var unify := 0.0


## Picks designs by seed. Designs in `used` (id -> true) are avoided while the
## pool for that slot has others left; picked ones are added to `used`.
static func pick(library: PixelGenSpriteLibrary, random_seed: int, used := {}) -> PixelGenEnemyRoster:
	var r := PixelGenEnemyRoster.new()
	var s := PixelGenSeedStream.new(random_seed)
	for i in REGULAR_COUNT:
		var role := PixelGenSpriteLibrary.ROLES[i]
		r.regular.append(_pick_one(library.ids_of(&"regular", role), s.derive("regular/%d" % i), used))
	for i in ELITE_COUNT:
		r.elite.append(_pick_one(library.ids_of(&"elite"), s.derive("elite/%d" % i), used))
	r.mini_boss = _pick_one(library.ids_of(&"mini_boss"), s.derive("mini_boss"), used)
	return r


static func _pick_one(pool: PackedStringArray, s: PixelGenSeedStream, used: Dictionary) -> String:
	if pool.is_empty():
		return ""
	var fresh := Array(pool).filter(func(id: String) -> bool: return not used.has(id))
	var options: Array = fresh if not fresh.is_empty() else Array(pool)
	var id: String = options[s.range_i(0, options.size() - 1)]
	used[id] = true
	return id


## Every slot as [kind, index, design id]: regulars, then elites, then the mini-boss.
func slots() -> Array:
	var out := []
	for i in regular.size():
		out.append([&"regular", i, regular[i]])
	for i in elite.size():
		out.append([&"elite", i, elite[i]])
	if not mini_boss.is_empty():
		out.append([&"mini_boss", 0, mini_boss])
	return out


## Replaces a slot's design with the next (`step` = 1) or previous (-1) one of
## the same pool: same role for regulars.
func swap(library: PixelGenSpriteLibrary, kind: StringName, index: int, step := 1) -> void:
	var current: String = regular[index] if kind == &"regular" else (elite[index] if kind == &"elite" else mini_boss)
	var pool: PackedStringArray
	match kind:
		&"regular":
			pool = library.ids_of(&"regular", PixelGenSpriteLibrary.ROLES[index])
		&"elite":
			pool = library.ids_of(&"elite")
		_:
			pool = library.ids_of(&"mini_boss")
	if pool.is_empty():
		return
	var next := pool[posmod(pool.find(current) + step, pool.size())]
	match kind:
		&"regular":
			regular[index] = next
		&"elite":
			elite[index] = next
		_:
			mini_boss = next


## Params for one design of this roster (recoloured, or unchanged).
func design_params(gen: PixelGenRecolor, id: String) -> PixelGenParams:
	if not recolor:
		var p := gen.params_for(id, gen.library.accent_hue(id))
		p.overrides.erase("hue_shift")
		return p
	var p := gen.params_for(id, hue, body_tint, 0, unify)
	if saturation != 1.0:
		p.overrides["accent_saturation"] = saturation
	if brightness != 1.0:
		p.overrides["accent_brightness"] = brightness
	return p


func render(gen: PixelGenRecolor, id: String) -> Image:
	return gen.render_image(design_params(gen, id))


## The roster in Arkerion's formats: "regular" (5 x 64 px side by side),
## "elite" (4 x 128 px side by side) and "mini_boss" (128 px). Missing designs
## stay transparent.
func sheets(gen: PixelGenRecolor) -> Dictionary:
	var out := {}
	out["regular"] = _strip(gen, regular, 64, REGULAR_COUNT)
	out["elite"] = _strip(gen, elite, 128, ELITE_COUNT)
	out["mini_boss"] = render(gen, mini_boss) if gen.library.has(mini_boss) \
		else Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	return out


func _strip(gen: PixelGenRecolor, ids: PackedStringArray, size: int, count: int) -> Image:
	var img := Image.create_empty(size * count, size, false, Image.FORMAT_RGBA8)
	for i in min(ids.size(), count):
		if gen.library.has(ids[i]):
			var d := render(gen, ids[i])
			img.blit_rect(d, Rect2i(Vector2i.ZERO, d.get_size()), Vector2i(i * size, 0))
	return img


## Writes "<name>_regular_enemy.png", "<name>_elite_enemy.png",
## "<name>_mini_boss.png" (the file names Arkerion looks for) and
## "<name>.roster.tres" into `dir`. Returns the paths written.
func export(gen: PixelGenRecolor, dir: String, name: String) -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(dir)
	var written := PackedStringArray()
	var s := sheets(gen)
	for key in ["regular", "elite", "mini_boss"]:
		var path := dir.path_join("%s_%s.png" % [name, "mini_boss" if key == "mini_boss" else key + "_enemy"])
		if (s[key] as Image).save_png(path) == OK:
			written.append(path)
	var preset := dir.path_join(name + ".roster.tres")
	if ResourceSaver.save(self, preset) == OK:
		written.append(preset)
	return written
