@tool
class_name PixelGenExporter
extends RefCounted
## Renders PixelGenAssets and writes them to disk, one at a time or in batches.
## Everything goes through PixelGenFrameBaker, so exports match the regression
## renders exactly. All functions that render are coroutines: call with await.

const PRESET_SUFFIX := ".pixelgen.tres"
## GIF encoding uses the gdgifexporter add-on when it is installed.
const GIF_EXPORTER := "res://addons/gdgifexporter/exporter.gd"
const GIF_QUANTIZER := "res://addons/gdgifexporter/quantization/median_cut.gd"


## Renders `asset`. Returns {"image": Image} (PNG, SHEET) or {"gif": PackedByteArray},
## {"error": String} on a problem, or {} if the baker was cancelled.
static func render(baker: PixelGenFrameBaker, asset: PixelGenAsset) -> Dictionary:
	var gen := PixelGenRegistry.find(asset.params.generator_id)
	if gen == null:
		return {"error": "unknown generator '%s'" % asset.params.generator_id}
	var frame := gen.frame_size(asset.params)
	match asset.kind:
		PixelGenAsset.Kind.PNG:
			var images := await baker.bake(gen, asset.params, PackedFloat64Array([asset.time]))
			return {"image": images[0]} if not images.is_empty() else {}
		PixelGenAsset.Kind.SHEET:
			var problem := asset.layout.check(frame)
			if not problem.is_empty():
				return {"error": problem}
			var images := await baker.bake(gen, asset.params, PixelGenFrameBaker.loop_times(asset.layout.frame_count()))
			return {"image": build_sheet(images, asset.layout, frame)} if not images.is_empty() else {}
		PixelGenAsset.Kind.GIF:
			if not ResourceLoader.exists(GIF_EXPORTER):
				return {"error": "GIF export needs the gdgifexporter add-on"}
			var images := await baker.bake(gen, asset.params, PixelGenFrameBaker.loop_times(asset.gif_frames))
			return {"gif": build_gif(images, asset.gif_frame_delay)} if not images.is_empty() else {}
	return {"error": "unknown asset kind"}


static func build_sheet(frames: Array[Image], layout: PixelGenSheetLayout, frame: Vector2i) -> Image:
	var sheet := Image.create_empty(layout.sheet_size(frame).x, layout.sheet_size(frame).y, false, Image.FORMAT_RGBA8)
	for i in min(frames.size(), layout.frame_count()):
		var img := frames[i]
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, frame), layout.frame_position(i, frame))
	return sheet


static func build_gif(frames: Array[Image], frame_delay: float) -> PackedByteArray:
	var gif_script = load(GIF_EXPORTER)
	var quantizer = load(GIF_QUANTIZER)
	var size := frames[0].get_size()
	var exporter = gif_script.new(size.x, size.y)
	for img in frames:
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		exporter.add_frame(img, frame_delay, quantizer)
	return exporter.export_file_data()


## Writes a rendered asset into `dir`: the PNG or GIF, its preset (so it can be
## re-baked), and a SpriteFrames .tres for sheets in res:// when asked.
## Returns the paths written; push_error()s and stops on the first failure.
static func save(asset: PixelGenAsset, result: Dictionary, dir: String) -> PackedStringArray:
	var written := PackedStringArray()
	DirAccess.make_dir_recursive_absolute(dir)
	var out := dir.path_join(asset.output_file())
	var err := OK
	if result.has("image"):
		err = (result.image as Image).save_png(out)
	elif result.has("gif"):
		var f := FileAccess.open(out, FileAccess.WRITE)
		err = FileAccess.get_open_error() if f == null else OK
		if f:
			f.store_buffer(result.gif)
			f.close()
	if err != OK:
		push_error("PixelGen: could not write %s: %s" % [out, error_string(err)])
		return written
	written.append(out)

	var preset := dir.path_join(asset.preset_file())
	err = ResourceSaver.save(asset, preset)
	if err != OK:
		push_error("PixelGen: could not write %s: %s" % [preset, error_string(err)])
		return written
	written.append(preset)

	if asset.sprite_frames and asset.kind == PixelGenAsset.Kind.SHEET and out.begins_with("res://"):
		var gen := PixelGenRegistry.find(asset.params.generator_id)
		var frames_path := dir.path_join(asset.file_name + "_frames.tres")
		err = write_sprite_frames(frames_path, out, asset.layout, gen.frame_size(asset.params), asset.fps)
		if err == OK:
			written.append(frames_path)
		else:
			push_error("PixelGen: could not write %s: %s" % [frames_path, error_string(err)])
	return written


## Writes a SpriteFrames resource that cuts `sheet_path` into frames. Written as
## text so it works before the sheet has been imported (e.g. from a batch run).
static func write_sprite_frames(path: String, sheet_path: String, layout: PixelGenSheetLayout, frame: Vector2i, fps: float) -> Error:
	var lines := PackedStringArray()
	lines.append('[gd_resource type="SpriteFrames" format=3]\n')
	lines.append('[ext_resource type="Texture2D" path="%s" id="1_sheet"]\n' % sheet_path)
	var refs := PackedStringArray()
	for i in layout.frame_count():
		var pos := layout.frame_position(i, frame)
		lines.append('[sub_resource type="AtlasTexture" id="frame_%d"]\natlas = ExtResource("1_sheet")\nregion = Rect2(%d, %d, %d, %d)\n' % [i, pos.x, pos.y, frame.x, frame.y])
		refs.append('{\n"duration": 1.0,\n"texture": SubResource("frame_%d")\n}' % i)
	lines.append('[resource]\nanimations = [{\n"frames": [%s],\n"loop": true,\n"name": &"default",\n"speed": %s\n}]\n' % [", ".join(refs), str(fps)])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string("\n".join(lines))
	f.close()
	return OK


## Renders and saves every "*.pixelgen.tres" asset in `dir` again (e.g. after a
## shader fix or to change the size). Returns one summary line per asset.
static func rebake_folder(baker: PixelGenFrameBaker, dir: String) -> PackedStringArray:
	var report := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(PRESET_SUFFIX):
			continue
		var asset := ResourceLoader.load(dir.path_join(f), "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenAsset
		if asset == null:
			report.append("SKIP %s (not a PixelGen asset)" % f)
			continue
		var result := await render(baker, asset)
		if result.has("error"):
			report.append("FAIL %s: %s" % [f, result.error])
			continue
		save(asset, result, dir)
		report.append("OK   %s" % asset.output_file())
	return report


## Makes `count` assets from consecutive seeds, starting at `first_seed`.
## Generators take turns in the order given. Seeds a generator rejects (see
## PixelGenerator.accepts()) are skipped. `name_pattern` may use {n} (counting
## from `first_index`), {seed} and {type} (e.g. "lava_world").
## With `palette_from_seed`, each asset's palette comes from its seed.
## Settings in template.params (tuning, light, rotation, size) are kept when
## they are for the same generator.
## Returns one dictionary per asset: name, type, seed, skipped (seeds), files.
static func batch(baker: PixelGenFrameBaker, generator_ids: Array, template: PixelGenAsset, dir: String,
		first_seed: int, count: int, name_pattern := "{type}_{seed}", first_index := 1,
		palette_from_seed := true) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var next_seed := first_seed
	for i in count:
		var gen := PixelGenRegistry.find(generator_ids[i % generator_ids.size()])
		if gen == null:
			push_error("PixelGen: unknown generator '%s'" % generator_ids[i % generator_ids.size()])
			return results
		var skipped := PackedInt64Array()
		var params: PixelGenParams
		while true:
			# Start from the template's settings (tuning, light, size...) when they
			# are for this generator; only the seed (and palette) change.
			if template.params and template.params.generator_id == gen.get_id():
				params = template.params.duplicate(true)
				params.random_seed = next_seed
			else:
				params = gen.make_params(next_seed)
				params.size_px = template.params.size_px if template.params else 100
			if palette_from_seed:
				params.colors = gen.random_colors(PixelGenSeedStream.new(next_seed).derive("palette"))
			var first := await baker.bake(gen, params, PackedFloat64Array([0.0]))
			next_seed += 1
			if first.is_empty() or gen.accepts(first[0]) or skipped.size() >= 100:
				break
			skipped.append(params.random_seed)

		var asset := template.duplicate(true) as PixelGenAsset
		asset.params = params
		var type := String(gen.get_id()).get_slice(".", 1)
		asset.file_name = name_pattern.format({"n": first_index + i, "seed": params.random_seed, "type": type})
		var result := await render(baker, asset)
		var entry := {"name": asset.file_name, "type": type, "seed": params.random_seed, "skipped": skipped, "files": PackedStringArray()}
		if result.has("error"):
			entry["error"] = result.error
		elif not result.is_empty():
			entry.files = save(asset, result, dir)
		results.append(entry)
	return results


## Works out planets 1..`count` of a galaxy (see PixelGenGalaxyStyle): a planet
## whose generator rejects its first frame is rolled again (same type). Only types
## that check frames are rendered here. Returns {"params": [...], "skipped": [...]}
## (one PackedInt64Array of rejected seeds per planet), or {} if cancelled.
static func galaxy_planets(baker: PixelGenFrameBaker, style: PixelGenGalaxyStyle, count: int, size_px := 100) -> Dictionary:
	var all_params: Array[PixelGenParams] = []
	var all_skipped: Array[PackedInt64Array] = []
	for i in count:
		var params: PixelGenParams
		var skipped := PackedInt64Array()
		for attempt in 50:
			params = style.planet_params(i, size_px, attempt)
			if params == null:
				return {"params": all_params, "skipped": all_skipped}
			var gen := PixelGenRegistry.find(params.generator_id)
			if not gen.checks_frames():
				break
			var first := await baker.bake(gen, params, PackedFloat64Array([0.0]))
			if first.is_empty():
				return {}
			if gen.accepts(first[0]):
				break
			skipped.append(params.random_seed)
		all_params.append(params)
		all_skipped.append(skipped)
	return {"params": all_params, "skipped": all_skipped}


## Writes "mini_bosses.png" (one 128 px frame per roster) and
## "mini_boss_hitboxes.txt" (a GDScript array of Rect2, ready for
## MINI_BOSS_HITBOX_FRAMES) into `dir`. Returns the paths written.
static func write_mini_boss_atlas(rosters: Array, dir: String) -> PackedStringArray:
	var written := PackedStringArray()
	var atlas := PixelGenGalaxyStyle.mini_boss_atlas(rosters)
	var png := dir.path_join("mini_bosses.png")
	if (atlas.image as Image).save_png(png) == OK:
		written.append(png)
	var txt := dir.path_join("mini_boss_hitboxes.txt")
	var f := FileAccess.open(txt, FileAccess.WRITE)
	if f:
		f.store_line("const MINI_BOSS_HITBOX_FRAMES: Array[Rect2] = [")
		for r: Rect2i in atlas.hitboxes:
			f.store_line("\tRect2(%d, %d, %d, %d)," % [r.position.x, r.position.y, r.size.x, r.size.y])
		f.store_line("]")
		f.close()
		written.append(txt)
	return written


## Makes planets 1..`count` of a galaxy into `dir` (planets as galaxy_planets()).
## `name_pattern` may use {n} (counting from `first_index`), {seed} and {type}.
## The style is saved next to them as "<name>.galaxy.tres" so the galaxy can be
## made again. Returns one dictionary per planet: name, type, seed, skipped, files.
## With a sprite `library`, each planet's enemies are written too (see
## PixelGenEnemyRoster.export), named after the planet: "<name>_regular_enemy.png" etc.
## Their paths are in each entry's "enemy_files".
## With `aliens`, procedural enemies are written instead (no library needed;
## see PixelGenGalaxyStyle.alien_rosters), plus the galaxy's mini-boss atlas
## "mini_bosses.png" and "mini_boss_hitboxes.txt" (one Rect2 per frame, as in
## Arkerion's mini_boss.gd). `frames` = 2 adds the firing row to regular sheets.
## `alien_style`: &"kit" (assembled from the part kit, when there is one) or &"painted".
static func batch_galaxy(baker: PixelGenFrameBaker, style: PixelGenGalaxyStyle, template: PixelGenAsset,
		dir: String, count: int, name_pattern := "planet_{n}", first_index := 1,
		library: PixelGenSpriteLibrary = null, aliens := false, frames := 1, alien_style := &"kit") -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var size_px := template.params.size_px if template.params else 100
	var planets := await galaxy_planets(baker, style, count, size_px)
	if planets.is_empty():
		return results
	if planets.params.size() < count:
		push_error("PixelGen: galaxy style '%s' has no planet types" % style.display_name)
	for i in planets.params.size():
		var params: PixelGenParams = planets.params[i]
		var gen := PixelGenRegistry.find(params.generator_id)
		var asset := template.duplicate(true) as PixelGenAsset
		asset.params = params
		var type := String(gen.get_id()).get_slice(".", 1)
		asset.file_name = name_pattern.format({"n": first_index + i, "seed": params.random_seed, "type": type})
		var result := await render(baker, asset)
		if result.is_empty():
			return results # cancelled
		var entry := {"name": asset.file_name, "type": type, "seed": params.random_seed, "skipped": planets.skipped[i], "files": PackedStringArray()}
		if result.has("error"):
			entry["error"] = result.error
		else:
			entry.files = save(asset, result, dir)
		results.append(entry)
	if aliens:
		var made := style.alien_rosters(planets.params.slice(0, results.size()))
		for i in results.size():
			made[i].frames = frames
			made[i].style = alien_style
			results[i]["enemy_files"] = made[i].export(null, dir, results[i].name)
		write_mini_boss_atlas(made, dir)
	elif library and not library.ids.is_empty():
		var recolor := PixelGenRecolor.new(library)
		var rosters := style.enemy_rosters(library, results.size())
		for i in results.size():
			results[i]["enemy_files"] = rosters[i].export(recolor, dir, results[i].name)
	var style_file := dir.path_join(style.file_name())
	if ResourceSaver.save(style, style_file) != OK:
		push_error("PixelGen: could not write " + style_file)
	return results
