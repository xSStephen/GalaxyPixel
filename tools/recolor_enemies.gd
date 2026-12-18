extends SceneTree
## Recolours enemy sprites from a sprite folder laid out like Arkerion's
## assets/sprites/enemies (see PixelGenSpriteLibrary). Runs headless: the
## recolour is done on the CPU.
##
## List what's in a folder:
##   Godot --headless --path . --script res://tools/recolor_enemies.gd -- --library=/abs/enemies --list
##
## Recolour a whole sheet, keeping its layout (Arkerion-ready):
##   ... -- --library=/abs/enemies --sheet=regular/kepler --hue=0.42 --tint=0.15 --out=/abs/dir --name=newplanet
##   writes newplanet_regular_enemy.png (elite/<name> -> <name>_elite_enemy.png, mini_boss -> mini_bosses.png)
##
## Recolour one design (writes <name>.png plus a .pixelgen.tres preset):
##   ... -- --library=/abs/enemies --design=elite/ember/2 --hue=0.8 --out=/abs/dir --name=violet_elite
##
## Colour options: --hue=<0..1> puts every design's accents on that hue;
## --hue-shift=<-0.5..0.5> moves them relative to their own colour instead.
## --tint=<0..1> colours the metal too. --saturation / --brightness scale accents.
## Exit code: 0 = done.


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
	var lib := PixelGenSpriteLibrary.new()
	if not args.has("library") or lib.scan(args.library) == 0:
		push_error("recolor_enemies: --library=<folder> with regular_enemy/, elite_enemy/ or mini_bosses.png")
		quit(1)
		return
	var gen := PixelGenRecolor.new(lib)
	PixelGenRegistry.register(gen)

	if args.has("list"):
		for id in lib.ids:
			var d: Dictionary = lib.designs[id]
			print("%-26s %-9s %-8s %dpx  accent hue %.3f" % [id, d.kind, d.role, lib.frame_size(id).x, lib.accent_hue(id)])
		print("recolor_enemies: %d designs in %s" % [lib.ids.size(), args.library])
		quit(0)
		return

	if not args.has("out") or not args.has("name"):
		push_error("recolor_enemies: pass --out=<folder> and --name=<base name>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args.out)

	if args.has("design"):
		if not lib.has(args.design):
			push_error("recolor_enemies: no design '%s' (try --list)" % args.design)
			quit(1)
			return
		var asset := PixelGenAsset.new()
		asset.kind = PixelGenAsset.Kind.PNG
		asset.file_name = args.name
		asset.params = _params(gen, args.design, args)
		var baker := PixelGenFrameBaker.new()
		root.add_child(baker)
		var files := PixelGenExporter.save(asset, await PixelGenExporter.render(baker, asset), args.out)
		print("recolor_enemies: wrote %s" % ", ".join(files))
		quit(0 if files.size() == 2 else 1)
		return

	if args.has("sheet"):
		var parts: PackedStringArray = args.sheet.split("/")
		var kind := StringName(parts[0])
		var group := parts[1] if parts.size() > 1 else ""
		var members := Array(lib.ids_of(kind)).filter(func(id): return lib.designs[id].group == group)
		if members.is_empty():
			push_error("recolor_enemies: no sheet '%s' (try --list)" % args.sheet)
			quit(1)
			return
		var sheet := Image.load_from_file(lib.designs[members[0]].path)
		sheet.convert(Image.FORMAT_RGBA8)
		for id in members:
			var rect: Rect2i = lib.designs[id].rect
			sheet.blit_rect(gen.render_image(_params(gen, id, args)), Rect2i(Vector2i.ZERO, rect.size), rect.position)
		var file_name: String = {&"regular": "%s_regular_enemy.png", &"elite": "%s_elite_enemy.png"}.get(kind, "mini_bosses.png")
		if file_name.contains("%s"):
			file_name = file_name % args.name
		var path: String = args.out.path_join(file_name)
		var err := sheet.save_png(path)
		print("recolor_enemies: %s %s (%d designs)" % ["wrote" if err == OK else "FAILED", path, members.size()])
		quit(0 if err == OK else 1)
		return

	push_error("recolor_enemies: pass --list, --sheet=... or --design=...")
	quit(1)


func _params(gen: PixelGenRecolor, id: String, args: Dictionary) -> PixelGenParams:
	var lib := gen.library
	var target: float = float(args.hue) if args.has("hue") else lib.accent_hue(id) + float(args.get("hue-shift", "0"))
	var p := gen.params_for(id, target, float(args.get("tint", "0")))
	if args.has("saturation"):
		p.overrides["accent_saturation"] = float(args.saturation)
	if args.has("brightness"):
		p.overrides["accent_brightness"] = float(args.brightness)
	return p
