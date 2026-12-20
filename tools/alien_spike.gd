extends SceneTree
## Spike A0 of procedural enemies: renders a sheet of generated grunts (one
## accent colour per row) so their quality can be judged next to hand-made art.
##
##   Godot --headless --path . --script res://tools/alien_spike.gd -- --out=/abs/dir
##
## Options: --seed=<first seed> (default 1), --cols=8, --rows=5, --scale=4 (the
## zoomed copy), --compare=/abs/sheet.png (shown above the grunts, zoomed the same).
## --roster: each row is one roster (seed first + row) in Arkerion's regular-enemy
## layout: grunt, spreader, tank, threat, spice. Writes alien_rosters*.png.
## --galaxy="<style name>" [--galaxy-seed=N] [--count=6]: previews a galaxy's
## generated enemies, one planet per row, plus its mini-boss atlas.
## --full: each roster as a block: the regular sheet with its firing row
## (320x128), the mini-boss with its hitbox drawn, then the elite sheet (512x128).
## Add --kit to assemble them from the part kit (res://part_library), and
## --family=<planet group> to steer them.
## --sheet=<name> [--seed=N] [--hue=0..1] [--frames=2]: writes Arkerion's files
## for that roster: "<name>_regular_enemy.png" (320x64, or 320x128 with the
## firing row), "<name>_elite_enemy.png" (512x128), "<name>_mini_boss.png"
## (128x128) and "<name>_mini_boss_hitbox.txt" (Rect2 as in mini_boss.gd).
## Otherwise writes alien_grunts.png (1x, 64 px cells) and alien_grunts_x<scale>.png.
## Exit code: 0 = done.

const Plans := preload("res://addons/pixelgen/enemies/alien_plans.gd")
## Accent hue per row: cyan, red, green, gold, violet, ...
const HUES := [0.52, 0.0, 0.33, 0.12, 0.78, 0.6, 0.92, 0.45]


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
	if not args.has("out"):
		push_error("alien_spike: pass --out=<folder>")
		quit(1)
		return
	var first := int(args.get("seed", "1"))
	if args.has("sheet"):
		DirAccess.make_dir_recursive_absolute(args.out)
		var hue := float(args.get("hue", "0.52"))
		var base: String = args.out.path_join(args.sheet)
		var err := Plans.regular_sheet(first, hue, 64, int(args.get("frames", "1"))).save_png(base + "_regular_enemy.png")
		err = maxi(err, Plans.elite_sheet(first, hue).save_png(base + "_elite_enemy.png"))
		var mini := Plans.render(&"mini_boss", first, hue)
		err = maxi(err, mini.save_png(base + "_mini_boss.png"))
		var hit := mini.get_used_rect()
		var f := FileAccess.open(base + "_mini_boss_hitbox.txt", FileAccess.WRITE)
		f.store_line("Rect2(%d, %d, %d, %d)" % [hit.position.x, hit.position.y, hit.size.x, hit.size.y])
		f.close()
		print("alien_spike: wrote %s_* (mini-boss hitbox Rect2(%d, %d, %d, %d))" % [base, hit.position.x, hit.position.y, hit.size.x, hit.size.y] if err == OK else "alien_spike: could not write %s_*" % base)
		quit(0 if err == OK else 1)
		return
	if args.has("galaxy"):
		# One row per planet of a galaxy style: its group and palette hue on the
		# left, then its generated regulars and elites, then the mini-boss atlas.
		var style: PixelGenGalaxyStyle = null
		for st in PixelGenRegistry.galaxy_styles():
			if st.display_name == args.galaxy:
				style = st.duplicate(true)
		if style == null:
			push_error("alien_spike: no galaxy style '%s'" % args.galaxy)
			quit(1)
			return
		if args.has("galaxy-seed"):
			style.galaxy_seed = int(args["galaxy-seed"])
		var count := int(args.get("count", "6"))
		var planets := []
		for i in count:
			planets.append(style.planet_params(i))
		var rosters := style.alien_rosters(planets)
		var out := Image.create_empty(16 + 320 + 512, count * 130 + 130, false, Image.FORMAT_RGBA8)
		out.fill(Color(0.16, 0.17, 0.22))
		for i in count:
			var r := rosters[i]
			var y := i * 130
			out.fill_rect(Rect2i(0, y, 12, 128), Color.from_hsv(r.hue, 0.8, 0.9))
			var sh := r.sheets(null)
			out.blend_rect(sh.regular, Rect2i(0, 0, 320, 64), Vector2i(16, y + 32))
			out.blend_rect(sh.elite, Rect2i(0, 0, 512, 128), Vector2i(16 + 320, y))
			print("planet %d: %-24s group %-12s hue %.2f" % [i + 1, (planets[i] as PixelGenParams).generator_id, r.family, r.hue])
		var atlas := PixelGenGalaxyStyle.mini_boss_atlas(rosters)
		var strip: Image = atlas.image
		strip.resize(mini(strip.get_width(), out.get_width()) , 128 * mini(strip.get_width(), out.get_width()) / strip.get_width())
		out.blend_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, count * 130))
		DirAccess.make_dir_recursive_absolute(args.out)
		var zoom_g := int(args.get("scale", "2"))
		out.resize(out.get_width() * zoom_g, out.get_height() * zoom_g, Image.INTERPOLATE_NEAREST)
		out.save_png(args.out.path_join("alien_galaxy_x%d.png" % zoom_g))
		quit(0)
		return
	if args.has("full"):
		var o := {"style": &"kit"} if args.has("kit") else {}
		if args.has("family"):
			o["family"] = StringName(args.family)
		var rows_f := int(args.get("rows", "3"))
		var zoom_f := int(args.get("scale", "3"))
		var out := Image.create_empty(640, rows_f * 264, false, Image.FORMAT_RGBA8)
		out.fill(Color(0.16, 0.17, 0.22))
		var t := Time.get_ticks_msec()
		for r in rows_f:
			var hue_r: float = HUES[r % HUES.size()]
			var y := r * 264
			var reg := Plans.regular_sheet(first + r, hue_r, 64, 2, o)
			out.blend_rect(reg, Rect2i(Vector2i.ZERO, reg.get_size()), Vector2i(0, y))
			var mini := Plans.render(&"mini_boss", first + r, hue_r, 64, 0, o)
			var hit := mini.get_used_rect()
			out.blend_rect(mini, Rect2i(0, 0, 128, 128), Vector2i(384, y))
			for e in [[hit.position.x, hit.position.y, hit.size.x, 1], [hit.position.x, hit.end.y - 1, hit.size.x, 1],
					[hit.position.x, hit.position.y, 1, hit.size.y], [hit.end.x - 1, hit.position.y, 1, hit.size.y]]:
				out.fill_rect(Rect2i(512 + e[0], y + e[1], e[2], e[3]), Color(1, 0.3, 0.3))
			out.blend_rect(mini, Rect2i(0, 0, 128, 128), Vector2i(512, y))
			var el := Plans.elite_sheet(first + r, hue_r, 64, o)
			out.blend_rect(el, Rect2i(Vector2i.ZERO, el.get_size()), Vector2i(0, y + 130))
		print("alien_spike: %d rosters in %d ms" % [rows_f, Time.get_ticks_msec() - t])
		DirAccess.make_dir_recursive_absolute(args.out)
		out.resize(out.get_width() * zoom_f, out.get_height() * zoom_f, Image.INTERPOLATE_NEAREST)
		out.save_png(args.out.path_join("alien_full_x%d.png" % zoom_f))
		quit(0)
		return
	var roster := args.has("roster")
	var cols := 5 if roster else int(args.get("cols", "8"))
	var rows := int(args.get("rows", "5"))
	var zoom := int(args.get("scale", "4"))
	var cell := 64
	var compare: Image = null
	if args.has("compare"):
		compare = Image.load_from_file(args.compare)
		if compare:
			compare.convert(Image.FORMAT_RGBA8)
	var top := compare.get_height() + 8 if compare else 0
	var width := maxi(cols * cell, compare.get_width() if compare else 0)
	var sheet := Image.create_empty(width, top + rows * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.16, 0.17, 0.22))
	if compare:
		sheet.blend_rect(compare, Rect2i(Vector2i.ZERO, compare.get_size()), Vector2i.ZERO)
	var t0 := Time.get_ticks_msec()
	for r in rows:
		if roster:
			var strip := Plans.regular_sheet(first + r, HUES[r % HUES.size()], cell)
			sheet.blend_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, top + r * cell))
			continue
		for c in cols:
			var img := Plans.render(&"grunt", first + r * cols + c, HUES[r % HUES.size()], cell)
			sheet.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i(c * cell, top + r * cell))
	print("alien_spike: %d enemies in %d ms" % [rows * cols, Time.get_ticks_msec() - t0])
	var base := "alien_rosters" if roster else "alien_grunts"
	DirAccess.make_dir_recursive_absolute(args.out)
	sheet.save_png(args.out.path_join(base + ".png"))
	var big := sheet.duplicate() as Image
	big.resize(sheet.get_width() * zoom, sheet.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	big.save_png(args.out.path_join("%s_x%d.png" % [base, zoom]))
	quit(0)
