extends SceneTree
## Fast checks that need no renderer:
##   Godot --headless --path . --script res://tools/unit_tests.gd
## Exit code: 0 = all passed.

var _fails := 0


func _initialize() -> void:
	_seed_stream_golden()
	_seed_stream_keys()
	_shader_seeds()
	_palettes()
	_params_round_trip()
	_sheet_layouts()
	_galaxy_styles()
	_planet_extras()
	_planet_groups()
	_enemy_recolor()
	_enemy_rosters()
	_aliens()
	_alien_galaxies()
	_alien_kit()
	print("unit_tests: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", what)


## These numbers decide every format-1 planet. If they change, every preset made
## with format 1 changes too, so this must never fail: add a new format instead.
## (Cross-checked against an independent Python implementation.)
func _seed_stream_golden() -> void:
	var golden := {
		0: [326572744, 3072924616, 1562916629],
		1234567: [2655607261, 3897823911, 3196802106],
		-1: [237140472, 174494881, 2469368541],
		9007199254740993: [1167063941, 930211156, 697343189],
	}
	for sd in golden:
		var s := PixelGenSeedStream.new(sd)
		var got := [s.next_u32(), s.next_u32(), s.next_u32()]
		_check(got == golden[sd], "seed stream golden values for %d: %s" % [sd, got])
	var d := PixelGenSeedStream.new(1234567).derive("Cloud/cloud_cover")
	_check([d.next_u32(), d.next_u32()] == [3198876450, 2096508969], "derived stream golden values")


func _seed_stream_keys() -> void:
	var a := PixelGenSeedStream.new(42).derive("palette").next_u32()
	var b := PixelGenSeedStream.new(42).derive("palette").next_u32()
	var c := PixelGenSeedStream.new(42).derive("shader_seed").next_u32()
	_check(a == b, "same key gives same stream")
	_check(a != c, "different keys give different streams")
	var ab := PixelGenSeedStream.new(42).derive("ab").next_u32()
	var a_b := PixelGenSeedStream.new(42).derive("a").derive("b").next_u32()
	_check(ab != a_b, "derive('a').derive('b') differs from derive('ab')")
	var s := PixelGenSeedStream.new(7)
	var lo := 1.0
	var hi := 0.0
	for i in 10000:
		var f := s.next_float()
		lo = min(lo, f)
		hi = max(hi, f)
	_check(lo >= 0.0 and hi < 1.0 and lo < 0.001 and hi > 0.999, "next_float covers [0, 1): %f..%f" % [lo, hi])


func _shader_seeds() -> void:
	var gen := PixelGenRegistry.find(&"planet.terran_wet") as PixelGenShaderPlanet
	var seen := {}
	var ok := true
	for sd in 20000:
		var p := gen.make_params(sd)
		var v := gen._shader_seed(p)
		ok = ok and v >= 1.0 and v <= 100.0 and is_equal_approx(v, snappedf(v, 0.01))
		seen[v] = true
	_check(ok, "format 1 shader seeds stay in 1..100 at 0.01 steps")
	_check(seen.size() > 8000, "format 1 gives many distinct shader seeds (%d of 20000)" % seen.size())
	var p0 := gen.make_params(1234567)
	p0.format_version = 0
	_check(is_equal_approx(gen._shader_seed(p0), 5.67), "format 0 shader seed is seed % 1000 / 100")


func _palettes() -> void:
	for gen in PixelGenRegistry.all():
		var a := gen.random_colors(PixelGenSeedStream.new(99).derive("palette"))
		var b := gen.random_colors(PixelGenSeedStream.new(99).derive("palette"))
		var c := gen.random_colors(PixelGenSeedStream.new(100).derive("palette"))
		_check(a == b, "%s: same stream gives same palette" % gen.get_id())
		_check(a != c, "%s: different seeds give different palettes" % gen.get_id())
		_check(a.size() == gen.default_colors().size(), "%s: palette length" % gen.get_id())


func _params_round_trip() -> void:
	var gen := PixelGenRegistry.find(&"planet.lava_world")
	var p := gen.make_params(31337)
	p.colors = gen.random_colors(PixelGenSeedStream.new(31337).derive("palette"))
	p.overrides["Land/size"] = 7.5
	_check(p.format_version == PixelGenParams.CURRENT_FORMAT, "make_params uses the current format")
	var path := "user://unit_test_preset.tres"
	_check(ResourceSaver.save(p, path) == OK, "preset saves")
	var q := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenParams
	_check(q != null and q.format_version == p.format_version, "format_version survives save/load")
	_check(q != null and q.colors == p.colors and q.overrides == p.overrides and q.random_seed == p.random_seed,
		"preset survives save/load")
	_check(PixelGenParams.new().format_version == 0, "new params default to format 0 (old presets stay old)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _sheet_layouts() -> void:
	var ark := PixelGenSheetLayout.arkerion_planet()
	_check(ark.frame_count() == 150 and ark.sheet_size(Vector2i(100, 100)) == Vector2i(5000, 300), "Arkerion planet sheet is 5000x300")
	_check(ark.check(Vector2i(100, 100)).is_empty(), "Arkerion layout accepts square 100px frames")
	_check(ark.check(Vector2i(300, 300)).is_empty(), "Arkerion layout accepts 300px frames (rings)")
	_check(not ark.check(Vector2i(400, 400)).is_empty(), "sheets over 16384px are refused")
	var bad := PixelGenSheetLayout.arkerion_planet()
	bad.rows = 5
	_check(not bad.check(Vector2i(100, 100)).is_empty(), "Arkerion layout refuses 50x5 (gcd would misread it)")
	bad.rows = 3
	bad.margin = 2
	_check(not bad.check(Vector2i(100, 100)).is_empty(), "Arkerion layout refuses margins")
	var g := PixelGenSheetLayout.grid(3, 2, 2)
	_check(g.sheet_size(Vector2i(200, 200)) == Vector2i(608, 406), "grid sheet size with margin")
	_check(g.frame_position(4, Vector2i(200, 200)) == Vector2i(202 + 2, 200 + 4), "frame 4 sits at column 1, row 1")
	var asset := PixelGenAsset.new()
	asset.file_name = "planet_21"
	_check(asset.output_file() == "planet_21.png" and asset.preset_file() == "planet_21.png.pixelgen.tres", "asset file names")
	asset.kind = PixelGenAsset.Kind.GIF
	_check(asset.output_file() == "planet_21.gif", "GIF asset file name")


## These lists decide what every built-in galaxy looks like. If they change,
## galaxies made earlier from a seed come out different.
func _galaxy_styles() -> void:
	PixelGenRegistry.find(&"planet.star") # names created in an unusual order must not matter
	var golden := {
		"Galaxy A: Debris": ["no_atmosphere", "no_atmosphere", "dust_world", "gas_giant_1", "crystal_world", "no_atmosphere", "asteroid", "asteroid", "comet", "crystal_world"],
		"Galaxy B: Storms": ["gas_giant_1", "hot_jupiter", "storm_giant", "pastel_giant", "ocean", "glowing_sea", "storm_giant", "ice_giant", "hot_jupiter", "ring_giant"],
	}
	var styles := PixelGenRegistry.galaxy_styles()
	_check(styles.size() >= 4, "built-in galaxy styles found (%d)" % styles.size())
	for st in styles:
		if golden.has(st.display_name):
			var types := range(10).map(func(i): return String(st.planet_params(i).generator_id).get_slice(".", 1))
			_check(types == golden[st.display_name], "%s planet types: %s" % [st.display_name, types])
		for i in 10:
			var p := st.planet_params(i)
			_check(st.generator_ids().has(p.generator_id), "%s only uses its own planet types" % st.display_name)
	# Same style and seed -> same planet, including colours.
	var a := styles[0].planet_params(3)
	var b := (styles[0].duplicate(true) as PixelGenGalaxyStyle).planet_params(3)
	_check(a.random_seed == b.random_seed and a.colors == b.colors, "a copied style gives the same planets")
	# Weight 0 means never.
	var only := PixelGenGalaxyStyle.new()
	only.planet_types = {"planet.lava_world": 1.0, "planet.ice_world": 0.0}
	_check(range(30).all(func(i): return only.planet_params(i).generator_id == &"planet.lava_world"), "weight 0 is never picked")
	# Extras: chance 0 never, chance 1 always; the rest of the planet stays the same.
	only.rings_chance = 1.0
	var ringed := only.planet_params(4)
	only.rings_chance = 0.0
	var plain := only.planet_params(4)
	_check(Array(ringed.extras) == ["rings"] and plain.extras.is_empty() and ringed.random_seed == plain.random_seed \
		and ringed.colors == plain.colors, "rings_chance adds rings and changes nothing else")
	var b_planets := styles[1].planet_params
	var halos := range(40).filter(func(i): return b_planets.call(i).extras.has("halo")).size()
	_check(halos > 10 and halos < 30, "Galaxy B gives about half its planets a halo (%d of 40)" % halos)
	# Tint 0 keeps the colours; tint 1 puts the palette on the galaxy hue.
	var lava := PixelGenRegistry.find(&"planet.lava_world").default_colors()
	_check(PixelGenGalaxyStyle.themed_palette(lava, 0.6, 0.0) == lava, "tint 0 keeps the colours")
	var blue := PixelGenGalaxyStyle.themed_palette(lava, 0.6, 1.0)
	var sum := Vector2.ZERO
	for c in blue:
		sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * c.s * c.v
	_check(absf(wrapf(sum.angle() / TAU - 0.6, -0.5, 0.5)) < 0.02, "tint 1 centres the palette on the galaxy hue")
	# Value ranges only touch layers that already vary the value per seed.
	var storms: PixelGenGalaxyStyle = styles[1]
	for i in 10:
		var p := storms.planet_params(i)
		for key in p.overrides:
			_check(PixelGenRegistry.find(p.generator_id).seeded_values().has(key), "storm range only on seeded layers (%s)" % key)
			_check(p.overrides[key] >= 0.28 and p.overrides[key] <= 0.4, "storm cloud cover in range")


const ENEMY_FIXTURES := "res://tools/fixtures/enemies"
const ENEMY_REFERENCE := "res://tools/reference/enemies"
## Settings the enemy reference images were made with: [file, target hue, body tint, saturation, brightness].
const ENEMY_CASES := [
	["teal", 0.42, 0.0, 1.0, 1.0],
	["orange_tinted", 0.07, 0.3, 1.0, 1.0],
	["violet_dim", 0.78, 0.15, 0.8, 0.85],
]


## Recolours every fixture sheet with each case, in the sheet's own layout.
## With -- --write-enemy-references the results become the new reference images.
static func enemy_recolor_sheets(lib: PixelGenSpriteLibrary, gen: PixelGenRecolor) -> Dictionary:
	var out := {}
	for case in ENEMY_CASES:
		var sheets := {}
		for id in lib.ids:
			var d: Dictionary = lib.designs[id]
			if not sheets.has(d.path):
				var img := Image.load_from_file(d.path)
				img.convert(Image.FORMAT_RGBA8)
				sheets[d.path] = img
			var p := gen.params_for(id, case[1], case[2])
			if case[3] != 1.0:
				p.overrides["accent_saturation"] = case[3]
			if case[4] != 1.0:
				p.overrides["accent_brightness"] = case[4]
			(sheets[d.path] as Image).blit_rect(gen.render_image(p), Rect2i(Vector2i.ZERO, d.rect.size), d.rect.position)
		for path in sheets:
			out["%s_%s.png" % [case[0], String(path).get_file().get_basename()]] = sheets[path]
	return out


func _enemy_recolor() -> void:
	var lib := PixelGenSpriteLibrary.new(ProjectSettings.globalize_path(ENEMY_FIXTURES))
	_check(lib.ids.size() == 11, "fixture library has 11 designs (%d)" % lib.ids.size())
	_check(lib.ids_of(&"regular").size() == 5 and lib.ids_of(&"elite").size() == 4 and lib.ids_of(&"mini_boss").size() == 2, "fixture kinds 5/4/2")
	_check(lib.designs["regular/testa/2"].role == &"tank" and lib.frame_size("elite/testa/0") == Vector2i(128, 128), "roles and frame sizes")
	_check(absf(lib.accent_hue("regular/testa/0") - 0.53) < 0.01, "accent hue of the cyan fixtures is 0.53")

	var gen := PixelGenRecolor.new(lib)
	PixelGenRegistry.register(gen)
	_check(PixelGenRegistry.find(&"enemy.recolor") == gen and PixelGenRegistry.of_category(&"planet").size() == 86, "registry: enemy generator registered, planets unchanged")
	var src := lib.image("elite/testa/1")
	_check(gen.render_image(gen.params_for("elite/testa/1", lib.accent_hue("elite/testa/1"))).get_data() == src.get_data(), "neutral recolour is an identical copy")
	var red := gen.render_image(gen.params_for("elite/testa/1", 0.0))
	_check(absf(wrapf(PixelGenRecolor.accent_hue_of(red), -0.5, 0.5)) < 0.01, "accents land on the target hue")
	var same_shape := true
	for y in src.get_height():
		for x in src.get_width():
			var a := src.get_pixel(x, y)
			var b := red.get_pixel(x, y)
			if a.a != b.a or (a.s < PixelGenRecolor.ACCENT_MIN_SATURATION or a.v < PixelGenRecolor.ACCENT_MIN_VALUE) and a != b:
				same_shape = false
	_check(same_shape, "without body tint only accent pixels change; alpha never changes")

	# Presets: the source design travels with the params and re-renders identically.
	var p := gen.params_for("regular/testa/3", 0.8, 0.2)
	var path := "user://unit_test_enemy.tres"
	ResourceSaver.save(p, path)
	var q := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenParams
	_check(q.overrides.get("source") == "regular/testa/3" and gen.render_image(q).get_data() == gen.render_image(p).get_data(), "enemy preset round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(gen.make_params(5).overrides.get("source") == gen.make_params(5).overrides.get("source"), "make_params picks a design by seed")

	# Reference images: the recolour must stay pixel-exact.
	var sheets := enemy_recolor_sheets(lib, gen)
	var write := "--write-enemy-references" in OS.get_cmdline_user_args()
	if write:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENEMY_REFERENCE))
	for f in sheets:
		var ref_path := ProjectSettings.globalize_path(ENEMY_REFERENCE.path_join(f))
		if write:
			(sheets[f] as Image).save_png(ref_path)
		var ref := Image.load_from_file(ref_path) if FileAccess.file_exists(ref_path) else null
		if ref:
			ref.convert(Image.FORMAT_RGBA8)
		_check(ref != null and ref.get_data() == (sheets[f] as Image).get_data(), "enemy reference %s" % f)


func _enemy_rosters() -> void:
	var lib := PixelGenSpriteLibrary.new(ProjectSettings.globalize_path(ENEMY_FIXTURES))
	var gen := PixelGenRecolor.new(lib)
	var a := PixelGenEnemyRoster.pick(lib, 42)
	var b := PixelGenEnemyRoster.pick(lib, 42)
	_check(a.regular == b.regular and a.elite == b.elite and a.mini_boss == b.mini_boss, "same seed, same roster")
	_check(a.regular.size() == 5 and a.elite.size() == 4 and lib.has(a.mini_boss), "roster has 5 regulars, 4 elites, a mini-boss")
	for i in 5:
		_check(lib.designs[a.regular[i]].role == PixelGenSpriteLibrary.ROLES[i], "regular slot %d has role %s" % [i, PixelGenSpriteLibrary.ROLES[i]])
	var unique := {}
	for id in a.elite:
		unique[id] = true
	_check(unique.size() == 4, "no elite twice in one roster")
	var before := a.mini_boss
	a.swap(lib, &"mini_boss", 0, 1)
	a.swap(lib, &"mini_boss", 0, -1)
	_check(a.mini_boss == before, "swap forward then back restores the design")
	a.swap(lib, &"elite", 2, 1)
	_check(lib.designs[a.elite[2]].kind == &"elite", "swapping an elite gives an elite")

	var sheets := a.sheets(gen)
	_check((sheets.regular as Image).get_size() == Vector2i(320, 64) and (sheets.elite as Image).get_size() == Vector2i(512, 128) \
		and (sheets.mini_boss as Image).get_size() == Vector2i(128, 128), "roster sheets in Arkerion's sizes")
	var first := (sheets.regular as Image).get_region(Rect2i(0, 0, 64, 64))
	_check(first.get_data() == a.render(gen, a.regular[0]).get_data(), "sheet slot 0 is the grunt design")
	a.recolor = false
	_check(a.render(gen, a.elite[0]).get_data() == lib.image(a.elite[0]).get_data(), "recolour off keeps the original pixels")
	a.recolor = true

	var dir := ProjectSettings.globalize_path("user://unit_test_roster")
	var files := a.export(gen, dir, "planet_99")
	_check(files.size() == 4 and FileAccess.file_exists(dir.path_join("planet_99_regular_enemy.png")) \
		and FileAccess.file_exists(dir.path_join("planet_99_elite_enemy.png")) and FileAccess.file_exists(dir.path_join("planet_99_mini_boss.png")),
		"roster export writes Arkerion's file names + roster file")
	var loaded := ResourceLoader.load(dir.path_join("planet_99.roster.tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenEnemyRoster
	_check(loaded != null and loaded.sheets(gen).regular.get_data() == (sheets.regular as Image).get_data(), "roster file re-makes the same sheets")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)

	# Unify: at 1 every accent lands on the target hue.
	var p := gen.params_for("elite/testa/0", 0.9, 0.0, 0, 1.0)
	var img := gen.render_image(p)
	var off := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.s >= PixelGenRecolor.ACCENT_MIN_SATURATION and c.v >= PixelGenRecolor.ACCENT_MIN_VALUE:
				off = max(off, absf(wrapf(c.h - 0.9, -0.5, 0.5)))
	_check(off < 0.02, "unify 1 puts every accent on the target hue (max off %.3f)" % off)

	# Galaxies: one roster per planet; Natural (tint 0) keeps the enemies' own colours.
	var styles := PixelGenRegistry.galaxy_styles()
	var rosters := styles[0].enemy_rosters(lib, 3)
	_check(rosters.size() == 3 and rosters.all(func(r): return r.recolor and r.unify == styles[0].enemy_unify), "galaxy rosters recolour")
	_check(styles[0].enemy_rosters(lib, 3)[2].elite == rosters[2].elite, "galaxy rosters are the same every time")
	var natural: PixelGenGalaxyStyle = styles[3]
	_check(natural.enemy_rosters(lib, 1)[0].recolor == false, "Natural style keeps enemy colours")


## Procedural enemies: fixed by their seed, and in Arkerion's style rules:
## hard alpha, mirrored silhouettes, filling most of the frame, few colours.
## Reference sheets keep the pixels exact; with -- --write-alien-references the
## results become the new references.
const ALIEN_REFERENCE := "res://tools/reference/aliens"
## [file, roster seed, accent hue]
const ALIEN_REFERENCE_SHEETS := [["cyan_1", 1, 0.52], ["red_10", 10, 0.0], ["gold_15", 15, 0.12]]


func _aliens() -> void:
	var script := load("res://addons/pixelgen/enemies/alien_generator.gd") as GDScript
	_check(script != null and script.can_instantiate(), "alien: generator script compiles")
	if script == null or not script.can_instantiate():
		return
	var gen = script.new()
	var a: Image = gen.render_image(gen.make_params(7))
	_check(a.get_data() == gen.render_image(gen.make_params(7)).get_data(), "alien: same seed, same pixels")
	_check(a.get_data() != gen.render_image(gen.make_params(8)).get_data(), "alien: different seeds differ")
	var hard := true
	var mirrored := true
	var colours := 0
	var widths := {}
	for role in gen.ROLES:
		widths[role] = []
		var big: bool = String(role).begins_with("elite") or role == &"mini_boss"
		var n := 128 if big else 64
		for sd in range(1, 13 if not big else 5):
			var p: PixelGenParams = gen.make_params(sd)
			p.overrides["role"] = role
			var img: Image = gen.render_image(p)
			_check(img.get_size() == Vector2i(n, n) and gen.frame_size(p) == Vector2i(n, n), "alien: %s is %d px" % [role, n])
			var seen := {}
			var lo := n
			var hi := -1
			for y in n:
				for x in n:
					var c := img.get_pixel(x, y)
					hard = hard and (c.a == 0.0 or c.a == 1.0)
					mirrored = mirrored and ((c.a > 0.0) == (img.get_pixel(n - 1 - x, y).a > 0.0))
					if c.a > 0.0:
						seen[c.to_rgba32()] = true
						lo = mini(lo, x)
						hi = maxi(hi, x)
			widths[role].append((hi - lo + 1) * 64 / n)
			colours = maxi(colours, seen.size())
	_check(hard, "alien: no half-transparent pixels")
	_check(mirrored, "alien: silhouettes mirror left-right")
	for role in widths:
		_check(widths[role].all(func(w): return w >= 26 and w <= 64), "alien: %s fills the frame (widths %s)" % [role, widths[role]])
	var avg := func(role): return widths[role].reduce(func(acc, w): return acc + w, 0) / float(widths[role].size())
	_check(avg.call(&"spreader") > avg.call(&"grunt") and avg.call(&"tank") > avg.call(&"grunt") * 0.9,
		"alien: spreaders are wider than grunts, tanks about as wide")
	_check(colours <= 96, "alien: at most 96 colours per sprite (%d)" % colours)
	var p: PixelGenParams = gen.make_params(11)
	p.overrides["accent_hue"] = 0.9
	p.overrides["role"] = &"threat"
	var path := "user://alien_round_trip.pixelgen.tres"
	ResourceSaver.save(p, path)
	var q := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenParams
	_check(q != null and gen.render_image(q).get_data() == gen.render_image(p).get_data(), "alien: preset round trip")
	var sheet: Image = gen.regular_sheet(p)
	_check(sheet.get_size() == Vector2i(320, 64), "alien: regular sheet is 320x64")
	_check(sheet.get_region(Rect2i(192, 0, 64, 64)).get_data() == gen.render_image(p).get_data(), "alien: sheet column 3 is the threat")
	var two: Image = gen.regular_sheet(p, 2)
	_check(two.get_size() == Vector2i(320, 128) and two.get_region(Rect2i(0, 0, 320, 64)).get_data() == sheet.get_data(),
		"alien: firing row goes under the normal row")
	_check(two.get_region(Rect2i(0, 64, 320, 64)).get_data() != sheet.get_data(), "alien: the firing row differs")
	var elites: Image = gen.elite_sheet(p)
	_check(elites.get_size() == Vector2i(512, 128), "alien: elite sheet is 512x128")
	var mini: Image = gen.mini_boss(p)
	var hit: Rect2i = gen.hitbox(mini)
	_check(mini.get_size() == Vector2i(128, 128) and hit.size.x > 40 and hit.size.y > 40 and Rect2i(0, 0, 128, 128).encloses(hit),
		"alien: mini-boss is 128 px with a hitbox inside the frame (%s)" % hit)
	p.size_px = 128
	_check(gen.render_image(p).get_size() == Vector2i(128, 128), "alien: scales to a 128 px canvas")

	var write := "--write-alien-references" in OS.get_cmdline_user_args()
	if write:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ALIEN_REFERENCE))
	for r in ALIEN_REFERENCE_SHEETS:
		var rp: PixelGenParams = gen.make_params(r[1])
		rp.overrides["accent_hue"] = r[2]
		var outputs := {
			"%s_regular_enemy.png" % r[0]: gen.regular_sheet(rp, 2),
			"%s_elite_enemy.png" % r[0]: gen.elite_sheet(rp),
			"%s_mini_boss.png" % r[0]: gen.mini_boss(rp),
		}
		for f in outputs:
			var img: Image = outputs[f]
			var ref_path := ProjectSettings.globalize_path(ALIEN_REFERENCE.path_join(f))
			if write:
				img.save_png(ref_path)
			var ref := Image.load_from_file(ref_path) if FileAccess.file_exists(ref_path) else null
			if ref:
				ref.convert(Image.FORMAT_RGBA8)
			_check(ref != null and ref.get_data() == img.get_data(), "alien reference %s" % f)


## Planet-group families, galaxy factions, generated rosters and the galaxy
## mini-boss atlas.
func _alien_galaxies() -> void:
	var plans = load("res://addons/pixelgen/enemies/alien_plans.gd")
	var giants: Dictionary = plans.faction(5, {"family": &"giants"})
	_check(giants.spice == "tentacles" and giants.mini == "creature" and plans.FAMILIES[&"giants"].hulls.has(giants.hull),
		"alien: the giants family prefers tentacles, creatures and its own hulls")
	_check(plans.faction(5) == plans.faction(5, {}) and not plans.faction(5).has("spice"), "alien: no options, no family")
	var g1: Dictionary = plans.faction(1, {"galaxy": 77})
	var g2: Dictionary = plans.faction(2, {"galaxy": 77})
	_check(g1.metal_hue == g2.metal_hue and g1.accent2 == g2.accent2 and g1.trim == g2.trim, "alien: one galaxy shares metal, accents and trim")
	_check(plans.faction(1).metal_hue != g1.metal_hue or plans.faction(2).metal_hue != g2.metal_hue, "alien: the galaxy look replaces the roster's own")
	_check(PixelGenEnemyRoster.palette_hue(PackedColorArray([Color(0.5, 0.5, 0.5)]), 0.3) == 0.3, "palette_hue falls back for grey palettes")

	# A generated roster: Arkerion's files, a roster file that re-makes them.
	var r := PixelGenEnemyRoster.generated(123, 0.6, &"artificial", 9)
	r.frames = 2
	_check(r.is_generated() and r.slots().size() == 10 and r.slots()[3][2] == "alien/threat", "generated roster slots")
	_check(r.render(null, "alien/grunt").get_size() == Vector2i(64, 64) and r.render(null, "alien/elite_1").get_size() == Vector2i(128, 128),
		"generated roster renders its slots")
	var sh := r.sheets(null)
	_check((sh.regular as Image).get_size() == Vector2i(320, 128) and (sh.elite as Image).get_size() == Vector2i(512, 128)
		and (sh.mini_boss as Image).get_size() == Vector2i(128, 128) and sh.hitbox == (sh.mini_boss as Image).get_used_rect(),
		"generated roster sheets in Arkerion's sizes")
	var dir := ProjectSettings.globalize_path("user://unit_test_alien_roster")
	var files := r.export(null, dir, "planet_7")
	_check(Array(files).map(func(f: String) -> String: return f.get_file()) == ["planet_7_regular_enemy.png", "planet_7_elite_enemy.png",
		"planet_7_mini_boss.png", "planet_7_mini_boss_hitbox.txt", "planet_7.roster.tres"], "generated roster export files: %s" % [files])
	var loaded := ResourceLoader.load(dir.path_join("planet_7.roster.tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenEnemyRoster
	_check(loaded != null and loaded.is_generated() and loaded.sheets(null).elite.get_data() == (sh.elite as Image).get_data()
		and loaded.sheets(null).regular.get_data() == (sh.regular as Image).get_data(), "generated roster file re-makes the same sheets")

	# Galaxies: families follow the planets' groups, mini-boss kinds are spread out.
	var style: PixelGenGalaxyStyle = PixelGenRegistry.galaxy_styles()[0]
	var planets := []
	for i in 8:
		planets.append(style.planet_params(i))
	var rosters := style.alien_rosters(planets)
	var again := style.alien_rosters(planets)
	var same := true
	var families := true
	var kinds := {}
	for i in rosters.size():
		same = same and rosters[i].alien_seed == again[i].alien_seed and rosters[i].mini_kind == again[i].mini_kind
		families = families and rosters[i].family == PixelGenRegistry.find((planets[i] as PixelGenParams).generator_id).get_group()
		var k: String = rosters[i].mini_kind if not rosters[i].mini_kind.is_empty() else plans.mini_kind(rosters[i].alien_seed, rosters[i].alien_opts())
		kinds[k] = kinds.get(k, 0) + 1
	_check(same, "galaxy alien rosters are the same every time")
	_check(families and rosters.all(func(x): return x.galaxy_seed == style.galaxy_seed), "galaxy alien rosters follow planet groups and share the galaxy")
	_check(kinds.size() == 4 and kinds.values().max() - kinds.values().min() <= 1, "galaxy mini-boss kinds are spread out: %s" % kinds)
	_check(rosters.all(func(x): return absf(wrapf(x.hue - style.color.h, -0.5, 0.5)) < 0.15), "galaxy alien accents stay near the galaxy colour")
	var adir := ProjectSettings.globalize_path("user://unit_test_alien_atlas")
	DirAccess.make_dir_recursive_absolute(adir)
	var written := PixelGenExporter.write_mini_boss_atlas(rosters.slice(0, 3), adir)
	var atlas := Image.load_from_file(adir.path_join("mini_bosses.png"))
	var txt := FileAccess.get_file_as_string(adir.path_join("mini_boss_hitboxes.txt"))
	_check(written.size() == 2 and atlas != null and atlas.get_size() == Vector2i(384, 128) and txt.count("Rect2(") == 3,
		"galaxy mini-boss atlas: 3 frames and 3 hitboxes")


## Halo and rings work on any planet: bigger frame, extra layers, palette unchanged.
func _planet_extras() -> void:
	var gen := PixelGenRegistry.find(&"planet.terran_wet") as PixelGenShaderPlanet
	var p := gen.make_params(77)
	var plain_frame := gen.frame_size(p)
	p.extras = PackedStringArray(["halo"])
	_check(gen.frame_size(p) == Vector2i(130, 130) and plain_frame == Vector2i(100, 100), "halo makes the frame 1.3x")
	p.extras = PackedStringArray(["halo", "rings"])
	var drawn := gen.def_for(p)
	_check(gen.frame_size(p) == Vector2i(300, 300) and drawn.get_layer("Rings") != null and drawn.get_layer("Halo") != null, "rings make the frame 3x, both layers drawn")
	_check(gen.def_for(p) == drawn and gen.def.layers.size() == 2, "variants are cached; the type itself is untouched")
	p.extras = PackedStringArray(["moons"])
	_check(gen.frame_size(p) == Vector2i(240, 240) and gen.def_for(p).get_layer("Moons") != null, "moons make the frame 2.4x")
	p.extras = PackedStringArray(["moons", "rings", "halo"])
	_check(gen.frame_size(p) == Vector2i(300, 300) and gen.def_for(p).layers.size() == 5, "three extras: frame 3x, five layers")
	p.extras = PackedStringArray(["aurora"])
	_check(gen.frame_size(p) == Vector2i(100, 100) and gen.def_for(p).get_layer("Aurora") != null, "aurora keeps the frame size")
	p.extras = PackedStringArray(["shield"])
	_check(gen.frame_size(p) == Vector2i(125, 125) and gen.def_for(p).get_layer("Shield") != null, "shield makes the frame 1.25x")
	p.extras = PackedStringArray(["halo", "rings"])
	var node := gen.create_node(p)
	p.extras = PackedStringArray()
	gen.apply(node, p)
	_check((node as PixelGenPlanetNode).get_layer_rect("Rings") == null, "switching extras off rebuilds the node")
	node.free()
	var gg2 := PixelGenRegistry.find(&"planet.gas_giant_2") as PixelGenShaderPlanet
	_check(not gg2.supports_extra(&"rings") and gg2.supports_extra(&"halo"), "a type with its own ring gets no extra rings")
	var comet := PixelGenRegistry.find(&"planet.comet") as PixelGenShaderPlanet
	var cp := comet.make_params(3)
	cp.extras = PackedStringArray(["halo", "rings", "moons"])
	_check(comet.def_for(cp) == comet.def and not (PixelGenRegistry.find(&"planet.galaxy") as PixelGenShaderPlanet).supports_extra(&"moons"),
		"comets and galaxies take no extras")
	var copy := gen.make_params(77)
	copy.extras = PackedStringArray(["rings"])
	_check(gen.random_colors(PixelGenSeedStream.new(1)).size() == gen.default_colors().size(), "extras take no palette slots")
	for id in [&"planet.desert", &"planet.ocean", &"planet.toxic", &"planet.storm_giant", &"planet.crystal_world", &"planet.shattered_planet",
			&"planet.ash_world", &"planet.ice_giant", &"planet.eyeball_world", &"planet.living_planet", &"planet.comet",
			&"planet.jungle_world", &"planet.hot_jupiter", &"planet.city_world", &"planet.binary_planets", &"planet.pulsar", &"planet.nebula",
			&"planet.swamp_world", &"planet.red_dwarf", &"planet.asteroid_belt", &"planet.wormhole", &"planet.dyson_sphere",
			&"planet.tundra", &"planet.reef_world", &"planet.volcanic_world", &"planet.chrome_world", &"planet.ringworld", &"planet.devoured_planet",
			&"planet.savanna", &"planet.ice_moon", &"planet.brown_dwarf", &"planet.binary_star", &"planet.space_station", &"planet.supernova_remnant",
			&"planet.autumn_world", &"planet.blue_giant", &"planet.rogue_planet", &"planet.asteroid_base", &"planet.quasar",
			&"planet.alien_flora", &"planet.fungal_world", &"planet.white_dwarf", &"planet.mining_world", &"planet.rift", &"planet.ion_storm",
			&"planet.dust_world", &"planet.evaporating_giant", &"planet.rubble_pile", &"planet.pulsating_star", &"planet.terraforming_world",
			&"planet.iron_world", &"planet.hurricane_world", &"planet.ring_giant", &"planet.wolf_rayet", &"planet.jump_gate", &"planet.planet_collision",
			&"planet.red_giant", &"planet.canyon_world", &"planet.contact_binary", &"planet.orbital_ring_world", &"planet.einstein_ring",
			&"planet.ruined_world", &"planet.glowing_sea", &"planet.salt_flats", &"planet.magnetar", &"planet.black_hole_binary",
			&"planet.pastel_giant", &"planet.iceberg_sea", &"planet.obsidian_world", &"planet.protostar", &"planet.habitat_cylinder", &"planet.dark_nebula",
			&"planet.ring_galaxy", &"planet.colliding_galaxies"]:
		var g := PixelGenRegistry.find(id)
		_check(g != null and g.random_colors(PixelGenSeedStream.new(5)).size() == g.default_colors().size(),
			"%s: recipe fills the whole palette" % id)


## Every planet type is in one of the groups, and the groups list them in order.
func _planet_groups() -> void:
	var grouped := PixelGenRegistry.grouped(&"planet")
	var ids := grouped.map(func(e): return e[0])
	_check(ids == PixelGenRegistry.PLANET_GROUPS.keys(), "all %d groups used, in order: %s" % [ids.size(), ids])
	var flat := []
	for e in grouped:
		flat.append_array(e[2])
	_check(flat == PixelGenRegistry.of_category(&"planet"), "grouped list keeps the type order (%d types)" % flat.size())
	_check(PixelGenRegistry.find(&"planet.storm_giant").get_group() == &"giants" and PixelGenRegistry.find(&"planet.star").get_group() == &"stars",
		"storm giant is a giant, star is a star")


## A tiny made-up part kit (so the test needs no drawn art): parts drawn as
## outlined boxes in the kit's colour keys, several per sheet.
func _kit_part(img: Image, r: Rect2i, glow: Color, glow_rect: Rect2i) -> void:
	img.fill_rect(r, Color(0.08, 0.08, 0.1))
	img.fill_rect(r.grow(-1), Color(0.35, 0.38, 0.45))
	img.fill_rect(Rect2i(r.position + glow_rect.position, glow_rect.size), glow)


func _kit_sheet(path: String, cells: Array, cell: Vector2i) -> void:
	var img := Image.create_empty(cell.x * cells.size() + 4, cell.y + 4, false, Image.FORMAT_RGBA8)
	for i in cells.size():
		var c: Array = cells[i]
		_kit_part(img, Rect2i(i * cell.x + 2, 2, c[0], c[1]), c[2], c[3])
	img.save_png(path)


func _alien_kit() -> void:
	var kit = load("res://addons/pixelgen/enemies/alien_kit.gd")
	var plans = load("res://addons/pixelgen/enemies/alien_plans.gd")
	_check(kit != null and kit.can_instantiate(), "alien kit script compiles")
	if kit == null or not kit.can_instantiate():
		return
	var root := ProjectSettings.globalize_path("user://unit_test_kit")
	DirAccess.make_dir_recursive_absolute(root.path_join("S"))
	DirAccess.make_dir_recursive_absolute(root.path_join("L"))
	var cyan := Color(0.1, 0.9, 1.0)
	var mag := Color(0.9, 0.2, 0.8)
	var s := root.path_join("S")
	var l := root.path_join("L")
	_kit_sheet(s.path_join("S1_hull.png"), [[24, 44, cyan, Rect2i(10, 4, 4, 30)], [30, 40, cyan, Rect2i(13, 6, 4, 20)],
		[36, 42, cyan, Rect2i(16, 30, 4, 8)], [28, 46, cyan, Rect2i(12, 2, 4, 6)]], Vector2i(48, 56))
	_kit_sheet(s.path_join("S2_body.png"), [[36, 36, mag, Rect2i(4, 4, 28, 10)], [40, 34, mag, Rect2i(4, 20, 32, 6)],
		[32, 38, mag, Rect2i(6, 6, 6, 26)]], Vector2i(48, 48))
	_kit_sheet(s.path_join("S3_wing.png"), [[16, 24, cyan, Rect2i(2, 18, 10, 2)], [14, 26, cyan, Rect2i(2, 20, 8, 2)]], Vector2i(24, 32))
	# Engines: the second has its glow at the bottom (wrong end) and is dropped.
	_kit_sheet(s.path_join("S4_engine.png"), [[10, 18, cyan, Rect2i(2, 1, 6, 3)], [10, 18, cyan, Rect2i(2, 14, 6, 3)]], Vector2i(16, 24))
	# Cores: the second is tall (a tiny ship, not a core) and is dropped.
	_kit_sheet(s.path_join("S8_core.png"), [[12, 12, cyan, Rect2i(3, 3, 6, 6)], [10, 22, cyan, Rect2i(3, 3, 4, 6)]], Vector2i(32, 32))
	_kit_sheet(s.path_join("S5_weapon.png"), [[10, 18, cyan, Rect2i(2, 14, 6, 3)]], Vector2i(16, 24))
	_kit_sheet(l.path_join("L1_hull.png"), [[48, 88, cyan, Rect2i(20, 8, 8, 60)], [60, 80, cyan, Rect2i(26, 10, 8, 40)],
		[72, 84, cyan, Rect2i(32, 60, 8, 16)]], Vector2i(96, 112))
	_kit_sheet(l.path_join("L2_body.png"), [[72, 72, mag, Rect2i(8, 8, 56, 20)], [80, 68, mag, Rect2i(8, 40, 64, 12)]], Vector2i(96, 96))
	_kit_sheet(l.path_join("L11_centre.png"), [[84, 84, cyan, Rect2i(30, 30, 24, 24)], [90, 80, mag, Rect2i(20, 20, 50, 40)]], Vector2i(96, 96))
	var dir := "user://unit_test_kit"
	kit.reload()
	var k: Dictionary = kit.kit(dir)
	var counts := {}
	for kind in [&"hull", &"body", &"wing", &"engine", &"core", &"weapon"]:
		counts[kind] = (k.S as Dictionary).get(kind, []).size()
	_check(counts == {&"hull": 4, &"body": 3, &"wing": 2, &"engine": 1, &"core": 1, &"weapon": 0},
		"alien kit: sheets cut into parts, rule breakers and skipped kinds left out: %s" % [counts])
	_check((k.L as Dictionary).get(&"centre", []).size() == 2 and kit.available(dir), "alien kit: large parts and centrepieces")
	_check(not kit.available("user://no_such_kit"), "alien kit: a missing folder is no kit")
	var wing: Dictionary = (k.S as Dictionary)[&"wing"][0]
	_check(wing.w == 16 and wing.h == 24 and wing.glow > 0.0 and wing.root_y == 11, "alien kit: parts are measured")

	var o := {"style": &"kit", "kit_dir": dir}
	var a: Image = plans.render(&"grunt", 7, 0.0, 64, 0, o)
	_check(a.get_size() == Vector2i(64, 64) and a.get_data() == plans.render(&"grunt", 7, 0.0, 64, 0, o).get_data(),
		"alien kit: same seed, same enemy")
	var hard := true
	var off_key := 0
	for y in 64:
		for x in 64:
			var c := a.get_pixel(x, y)
			hard = hard and (c.a == 0.0 or c.a == 1.0)
			if c.a > 0.5 and c.s > 0.3 and c.v > 0.3 and absf(c.h - 0.5) < 0.08:
				off_key += 1
	_check(hard and off_key == 0, "alien kit: hard alpha, cyan recoloured to the accent (%d cyan pixels left)" % off_key)
	var used := a.get_used_rect()
	_check(used.position.x >= 1 and used.position.y >= 1 and used.end.x <= 63 and used.end.y <= 63, "alien kit: the enemy fits the frame")
	_check(plans.render(&"grunt", 7, 0.0, 64, 1, o).get_data() != a.get_data(), "alien kit: the firing pose differs")
	var sheet: Image = plans.regular_sheet(7, 0.3, 64, 1, o)
	var distinct := {}
	for i in 5:
		distinct[sheet.get_region(Rect2i(i * 64, 0, 64, 64)).get_data()] = true
	_check(distinct.size() == 5, "alien kit: five different regulars")
	# A variant changes its own slot only.
	var vo := {"style": &"kit", "kit_dir": dir, "variants": {"grunt": 12345}}
	var vsheet: Image = plans.regular_sheet(7, 0.3, 64, 1, vo)
	var others_same := true
	for i in range(1, 5):
		var rect := Rect2i(i * 64, 0, 64, 64)
		others_same = others_same and vsheet.get_region(rect).get_data() == sheet.get_region(rect).get_data()
	_check(others_same and vsheet.get_region(Rect2i(0, 0, 64, 64)).get_data() != sheet.get_region(Rect2i(0, 0, 64, 64)).get_data(),
		"alien kit: a slot's variant leaves the other slots alone")
	var big: Image = plans.render(&"elite_2", 7, 0.3, 64, 0, o)
	var boss: Image = plans.render(&"mini_boss", 7, 0.3, 64, 0, o)
	_check(big.get_size() == Vector2i(128, 128) and boss.get_size() == Vector2i(128, 128) and boss.get_used_rect().size.x >= 80,
		"alien kit: elites and mini-boss at 128 px from the large parts")
	var none := {"style": &"kit", "kit_dir": "user://no_such_kit"}
	_check(plans.render(&"grunt", 7, 0.3, 64, 0, none).get_data() == plans.render(&"grunt", 7, 0.3).get_data(),
		"alien kit: no kit, painted instead")
	kit.reload()
