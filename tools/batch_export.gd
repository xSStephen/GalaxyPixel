extends SceneTree
## Batch-exports generated assets, or re-bakes a folder of them. Needs a real
## renderer (not --headless). Works in any project that has addons/pixelgen.
##
## Make assets from consecutive seeds (generators take turns):
##   Godot --path . --script res://tools/batch_export.gd -- \
##     --types=planet.lava_world,planet.ice_world --seed=1000 --count=10 \
##     --out=res://exports/galaxy_a --name=planet_{n} --index=21 --layout=arkerion
##
## Options:
##   --types     generator ids, comma separated (see PixelGenRegistry)
##   --seed      first seed (default 1)      --count   how many (default 1)
##   --out       folder: res://..., user://... or an absolute path
##   --name      file name pattern with {n}, {seed}, {type} (default {type}_{seed})
##   --index     first {n} (default 1)       --size    body size in px (default 100)
##   --kind      sheet | png | gif (default sheet)
##   --layout    arkerion (50x3, default) or COLSxROWS, e.g. 10x6
##   --margin    sheet margin in px (default 0)
##   --gif-frames, --gif-delay   GIF length (default 60 frames, 0.05 s)
##   --keep-palette   use the default palette instead of one from the seed
##   --sprite-frames  also write <name>_frames.tres (SpriteFrames) for sheets in res://
##
## Make a whole galaxy from a style (built-in name or a .galaxy.tres file):
##   Godot --path . --script res://tools/batch_export.gd -- \
##     --galaxy="Galaxy A: Debris" --galaxy-seed=2101 --count=10 \
##     --out=/abs/folder --name=planet_{n} --index=21
##   (--galaxy-seed is optional; --kind/--layout/--size work as above.
##    Add --library=<enemy sprite folder> to write each planet's enemies too,
##    or --aliens for procedural enemies plus mini_bosses.png and its hitboxes;
##    --frames=2 adds the firing row to the regular sheets; --painted paints
##    them instead of assembling them from the part kit in res://part_library.)
##
## Re-bake every *.pixelgen.tres asset in a folder (add --library=<enemy sprite
## folder> when it holds recoloured enemies):
##   Godot --path . --script res://tools/batch_export.gd -- --rebake=res://exports/galaxy_a
##
## Exit code: 0 = everything written.


func _initialize() -> void:
	_run.call_deferred()


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else ""
	return out


func _run() -> void:
	var args := _args()
	var baker := PixelGenFrameBaker.new()
	root.add_child(baker)

	if args.has("library"):
		# Enemy presets need the sprite folder their designs come from.
		PixelGenRegistry.register(PixelGenRecolor.new(PixelGenSpriteLibrary.new(args.library)))

	if args.has("rebake"):
		var report := await PixelGenExporter.rebake_folder(baker, args.rebake)
		for line in report:
			print(line)
		print("batch_export: re-baked %d assets in %s" % [report.size(), args.rebake])
		quit(0 if report.size() > 0 and not "\n".join(report).contains("FAIL") else 1)
		return

	if not (args.has("types") or args.has("galaxy")) or not args.has("out"):
		push_error("batch_export: pass --types=... or --galaxy=..., and --out=... (see the top of this file)")
		quit(1)
		return

	var template := PixelGenAsset.new()
	template.params = PixelGenParams.new()
	template.params.size_px = int(args.get("size", "100"))
	template.kind = {"sheet": PixelGenAsset.Kind.SHEET, "png": PixelGenAsset.Kind.PNG, "gif": PixelGenAsset.Kind.GIF}[args.get("kind", "sheet")]
	var layout_arg: String = args.get("layout", "arkerion")
	if layout_arg == "arkerion":
		template.layout = PixelGenSheetLayout.arkerion_planet()
	else:
		var parts := layout_arg.split("x")
		template.layout = PixelGenSheetLayout.grid(int(parts[0]), int(parts[1]), int(args.get("margin", "0")))
	template.gif_frames = int(args.get("gif-frames", "60"))
	template.gif_frame_delay = float(args.get("gif-delay", "0.05"))
	template.sprite_frames = args.has("sprite-frames")

	if args.has("galaxy"):
		var style := _find_style(args.galaxy)
		if style == null:
			push_error("batch_export: no galaxy style '%s'" % args.galaxy)
			quit(1)
			return
		if args.has("galaxy-seed"):
			style.galaxy_seed = int(args["galaxy-seed"])
		var library: PixelGenSpriteLibrary = PixelGenSpriteLibrary.new(args.library) if args.has("library") else null
		var planets := await PixelGenExporter.batch_galaxy(baker, style, template, args.out,
			int(args.get("count", "10")), args.get("name", "planet_{n}"), int(args.get("index", "1")), library,
			args.has("aliens"), int(args.get("frames", "1")), &"painted" if args.has("painted") else &"kit")
		for r in planets:
			var enemies := "  + %d enemy files" % r.enemy_files.size() if r.has("enemy_files") else ""
			print("%s %-16s %-14s seed %d%s" % ["FAIL" if r.has("error") else "OK  ", r.name, r.type, r.seed, enemies])
		print("batch_export: galaxy '%s' (seed %d): %d planets + %s in %s" % [style.display_name, style.galaxy_seed, planets.size(), style.file_name(), args.out])
		quit(0 if planets.size() == int(args.get("count", "10")) and planets.all(func(r): return not r.files.is_empty()) else 1)
		return

	var types := Array(args.types.split(",")).map(func(t: String) -> StringName: return StringName(t.strip_edges()))
	var results := await PixelGenExporter.batch(baker, types, template, args.out,
		int(args.get("seed", "1")), int(args.get("count", "1")), args.get("name", "{type}_{seed}"),
		int(args.get("index", "1")), not args.has("keep-palette"))

	var ok := results.size() == int(args.get("count", "1"))
	for r in results:
		var skipped := "" if r.skipped.is_empty() else "  (skipped seeds %s)" % ", ".join(Array(r.skipped).map(func(s): return str(s)))
		if r.has("error"):
			ok = false
			print("FAIL %-16s %-14s seed %d: %s" % [r.name, r.type, r.seed, r.error])
		else:
			ok = ok and not r.files.is_empty()
			print("OK   %-16s %-14s seed %d%s" % [r.name, r.type, r.seed, skipped])
	print("batch_export: %d assets in %s" % [results.size(), args.out])
	quit(0 if ok else 1)


## A built-in style by display name (case-insensitive), or a .galaxy.tres path.
func _find_style(name_or_path: String) -> PixelGenGalaxyStyle:
	if name_or_path.ends_with(".tres"):
		var loaded := ResourceLoader.load(name_or_path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenGalaxyStyle
		return loaded.duplicate(true) if loaded else null
	for st in PixelGenRegistry.galaxy_styles():
		if st.display_name.to_lower() == name_or_path.to_lower():
			return st.duplicate(true)
	return null
