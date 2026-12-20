extends SceneTree
## Drives the PixelPlanets app (app/App.tscn): every generator, every control,
## the live preview against tools/reference, every export type, presets and
## batches. Uses its own settings file and exports into user://test_exports.
## Needs a real renderer (not --headless):
##   Godot --path . --script res://tools/app_smoke.gd -- /abs/path/to/tools/reference
## Exit code: 0 = all checks passed.

const TEST_EXPORTS := "user://test_exports"
var fails := 0


func _initialize() -> void:
	_go.call_deferred()


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _preview_equals(app, ref_path: String) -> bool:
	app.gen.set_loop_time(app.planet_node, 0.37)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var a: Image = app._viewport.get_texture().get_image()
	var b := Image.load_from_file(ref_path)
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	app.gen.set_live(app.planet_node, true)
	return a.get_size() == b.get_size() and a.get_data() == b.get_data()


func _go() -> void:
	var ref_dir: String = OS.get_cmdline_user_args()[0]
	var dir := ProjectSettings.globalize_path(TEST_EXPORTS)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))

	var app = load("res://app/App.tscn").instantiate()
	app.settings_path = "user://test_settings.cfg"
	root.add_child(app)
	app.reveal_exports = false
	app.export_folder = dir
	await _frames(5)

	# Every generator: preview equals both reference sets; every control works.
	for idx in app.generators.size():
		app._seed.text = "1234567"
		app.select_type(idx)
		await _frames(3)
		var g: PixelGenerator = app.gen
		var name := String(g.get_id()).trim_prefix("planet.").to_pascal_case()
		check(app.params.format_version == PixelGenParams.CURRENT_FORMAT, name + " uses the current format")
		check(app._color_flow.get_child_count() == g.default_colors().size(), name + " colour buttons")
		check(app._layer_flow.get_child_count() == g.layer_names().size(), name + " layer buttons")
		check(app._tune_box.get_child_count() > g.layer_names().size(), name + " tune rows")
		app.params.format_version = 0
		app._apply()
		check(await _preview_equals(app, ref_dir.path_join("%s_1234567_0p37.png" % name)), name + " preview == format 0 reference")
		app.params.format_version = 1
		app._from_seed.button_pressed = true # palette from the seed
		check(await _preview_equals(app, ref_dir.path_join("%s_1234567_0p37_f1.png" % name)), name + " preview == format 1 reference")
		app._from_seed.button_pressed = false

		app._rotation.value = 1.0
		check(app.params.custom_rotation and app.params.rotation == 1.0, name + " rotation")
		app._dither.button_pressed = false
		app._dither.button_pressed = true
		check(app.params.dither, name + " dither toggle")
		var layer_button: Button = app._layer_flow.get_child(0)
		layer_button.button_pressed = false
		check(app.params.hidden_layers.has(g.layer_names()[0]) and not app.planet_node.get_layer_rect(g.layer_names()[0]).visible, name + " hide layer")
		layer_button.button_pressed = true
		check(app.params.hidden_layers.is_empty(), name + " show layer")
		app._pixels.text = "64"
		app._on_pixels_changed()
		await _frames(2)
		check(app._viewport.size == g.frame_size(app.params) and app.params.size_px == 64, name + " pixels")
		app._pixels.text = "100"
		app._on_pixels_changed()
		app._colors_text.text = "#ff0000\n#00ff00"
		app._apply_colors_text()
		check(app.params.colors.size() == g.default_colors().size() and app.params.colors[0] == Color.RED, name + " import colours")
		app._rebuild_colors.call_deferred()

	# Tuning: a TUNE slider writes an override and reaches the shader.
	app._seed.text = "1234567"
	app.select_type(0)
	await _frames(2)
	var slider: HSlider = null
	for row in app._tune_box.get_children():
		for c in row.get_children():
			if c is HSlider and slider == null:
				slider = c
	slider.value = slider.max_value
	var key: String = app.params.overrides.keys()[0] if not app.params.overrides.is_empty() else ""
	check(key != "", "tune slider writes an override")
	if key != "":
		var mat: ShaderMaterial = app.planet_node.get_layer_material(key.get_slice("/", 0))
		check(is_equal_approx(float(mat.get_shader_parameter(key.get_slice("/", 1))), slider.max_value), "tune slider reaches the shader")

	# Exports: Arkerion sheet, grid sheet with gap, PNG, GIF; each with a preset.
	app._name.text = "planet_{n}"
	app._index.text = "21"
	var out := {}
	for o in [0, 1, 2, 3]:
		app._output.select(app._output.get_item_index(o))
		app._cols.text = "3"
		app._rows.text = "2"
		app._margin.text = "2"
		app._gif_frames.text = "4"
		app._name.text = "out_%d" % o
		var files: PackedStringArray = await app.export_current()
		out[o] = files
		check(files.size() == 2 and files[1].ends_with(".pixelgen.tres"), "export %d wrote file + preset: %s" % [o, files])
	check(Image.load_from_file(out[0][0]).get_size() == Vector2i(5000, 300), "Arkerion sheet is 5000x300")
	check(Image.load_from_file(out[1][0]).get_size() == Vector2i(308, 206), "grid sheet 3x2 with 2px gap")
	check(Image.load_from_file(out[2][0]).get_size() == Vector2i(100, 100), "PNG is 100x100")
	check(FileAccess.get_file_as_bytes(out[3][0]).slice(0, 6).get_string_from_ascii() == "GIF89a", "GIF written")

	# Re-baking the folder gives identical images.
	var before := {}
	for o in [0, 1, 2]:
		before[o] = Image.load_from_file(out[o][0]).get_data()
	var report: PackedStringArray = await PixelGenExporter.rebake_folder(app.baker, dir)
	check(report.size() == 4 and not "\n".join(report).contains("FAIL"), "re-bake: %s" % [report])
	for o in [0, 1, 2]:
		check(Image.load_from_file(out[o][0]).get_data() == before[o], "export %d identical after re-bake" % o)

	# Presets: save, change everything, load back.
	app.select_type(app.generators.find(PixelGenRegistry.find(&"planet.gas_giant_2")))
	app._seed.text = "777"
	app._on_seed_changed()
	app.params.set("tuning/GasLayers/stretch", 3.5)
	app._output.select(app._output.get_item_index(1))
	var preset := dir.path_join("my_planet.pixelgen.tres")
	check(app.save_preset(preset) == OK, "preset saves")
	app.select_type(0)
	check(app.load_preset(preset), "preset loads")
	check(app.gen.get_id() == &"planet.gas_giant_2" and app.params.random_seed == 777 and is_equal_approx(app.params.get("tuning/GasLayers/stretch"), 3.5) \
		and app._output.get_selected_id() == 1 and app._type_buttons[app.selected_type()].button_pressed, "preset restores type, seed, tuning and output")

	# Batch: asteroids from seed 5003; 5003 is too small and gets skipped.
	app.select_type(app.generators.find(PixelGenRegistry.find(&"planet.asteroid")))
	app._output.select(app._output.get_item_index(2))
	app._seed.text = "5003"
	app._on_seed_changed()
	app._name.text = "asteroid_{seed}"
	app._count.text = "3"
	var results: Array = await app.export_batch()
	check(results.size() == 3 and Array(results[0].skipped) == [5003], "batch skips seed 5003: %s" % [results.map(func(r): return [r.seed, Array(r.skipped)])])

	# GALAXY tab: grid, opening a planet, export, style files.
	app._index.text = "21"
	app._galaxy_count.text = "10"
	app.set_galaxy_style(app._galaxy_styles[0].duplicate(true))
	app.set_mode(app.Mode.GALAXY)
	await _frames(2)
	while app._galaxy_running:
		await process_frame
	await _frames(3)
	check(app._center_galaxy.visible and not app._center_planet.visible and app._galaxy_cells.size() == 10, "GALAXY mode shows 10 planet cards")
	var grid_types: Array = app._galaxy_params.map(func(p): return String(p.generator_id).get_slice(".", 1))
	check(grid_types == ["no_atmosphere", "no_atmosphere", "dust_world", "gas_giant_1", "crystal_world", "no_atmosphere", "asteroid", "asteroid", "comet", "crystal_world"],
		"galaxy A planets in the app: %s" % [grid_types])
	check(app._galaxy_cells[0].label.text == "21" and app._galaxy_cells[9].label.text == "30", "grid numbered 21..30")
	var third: PixelGenParams = app._galaxy_params[2]
	app.open_galaxy_planet(2)
	check(app.mode == app.Mode.PLANET and app._center_planet.visible and app.params.random_seed == third.random_seed and app.params.colors == third.colors \
		and app._index.text == "23", "opening planet 23 shows it in PLANET mode")
	app._index.text = "21"
	app._output.select(app._output.get_item_index(2)) # PNG keeps this quick
	app._name.text = "planet_{n}"
	var gdir := dir.path_join("galaxy")
	app.export_folder = gdir
	app.set_mode(app.Mode.GALAXY)
	while app._galaxy_running:
		await process_frame
	var gresults: Array = await app.export_galaxy()
	check(gresults.size() == 10 and gresults.all(func(r): return r.files.size() == 2), "galaxy export wrote 10 planets + presets")
	check(FileAccess.file_exists(gdir.path_join("galaxy_a_debris.galaxy.tres")), "galaxy export saved the style file")
	var p21 := load(gdir.path_join("planet_21.png.pixelgen.tres")) as PixelGenAsset
	check(p21 != null and p21.params.random_seed == app._galaxy_params[0].random_seed and p21.params.colors == app._galaxy_params[0].colors,
		"exported planet_21 is the grid's first planet")
	app.galaxy.galaxy_seed = 999
	check(app.save_galaxy_style(gdir.path_join("mine.galaxy.tres")) == OK, "style saves")
	app.set_galaxy_style(app._galaxy_styles[1].duplicate(true))
	check(app.load_galaxy_style(gdir.path_join("mine.galaxy.tres")) and app.galaxy.galaxy_seed == 999 and app._galaxy_seed.text == "999", "style loads")
	app.export_folder = dir

	# ALIENS tab: generated enemies are the default.
	check(app.enemy_source == &"generated" and app.roster.is_generated(), "enemies are generated by default")
	app.select_type(app.generators.find(PixelGenRegistry.find(&"planet.gas_giant_1")))
	app._enemy_seed.text = "7"
	app._new_roster()
	app.set_mode(app.Mode.ALIENS)
	await _frames(3)
	check(app._center_aliens.visible and not app._center_planet.visible and not app._center_galaxy.visible and app._mode_buttons[2].button_pressed,
		"ALIENS mode shows its grid")
	check(app.roster.family == &"giants", "FAMILY AUTO follows the planet's group (%s)" % app.roster.family)
	check(app._alien_cells.all(func(c): return (c.rect as TextureRect).texture != null), "10 alien cells with sprites")
	var mini_tex: Texture2D = app._alien_cells[9].rect.texture
	check(mini_tex.get_size() == Vector2(128, 128) and app._alien_cells[0].rect.texture.get_size() == Vector2(64, 64), "regulars are 64 px, the mini-boss 128 px")
	app.select_alien_slot(3)
	await _frames(2)
	check(app._variant_box.get_child_count() == 8, "8 variants for the selected slot")
	var threat_before: Image = (app._alien_cells[3].rect.texture as Texture2D).get_image()
	var seeds: PackedInt64Array = app.AlienPlans.variant_seeds(app.roster.alien_seed, &"threat", app.roster.shape_seed(&"threat"))
	app.pick_alien_variant(seeds[3])
	check(app.roster.variants.get("threat") == seeds[3] and (app._alien_cells[3].rect.texture as Texture2D).get_image().get_data() != threat_before.get_data()
		and app._enemy_cells[3].rect.texture != null, "picking a variant changes that slot")
	check((app._alien_cells[0].rect.texture as Texture2D).get_image().get_data() == (app._enemy_cells[0].rect.texture as Texture2D).get_image().get_data(),
		"the strip under the planet shows the same enemies")
	(app._frames_toggle as Button).button_pressed = true
	check(app.enemy_frames == 2 and app._alien_cells[0].frames.size() == 2, "FIRING ROW gives the regulars their firing frame")
	app._index.text = "21"
	app._name.text = "planet_{n}"
	var afiles: PackedStringArray = app.export_enemies()
	var areg := Image.load_from_file(dir.path_join("planet_21_regular_enemy.png"))
	check(afiles.size() == 5 and areg != null and areg.get_size() == Vector2i(320, 128)
		and FileAccess.file_exists(dir.path_join("planet_21_mini_boss_hitbox.txt")), "EXPORT ENEMIES writes generated sheets, hitbox and roster")
	check(app.save_roster(dir.path_join("aliens.roster.tres")) == OK, "generated roster saves")
	app._enemy_seed.text = "8"
	app._new_roster()
	check(app.load_roster(dir.path_join("aliens.roster.tres")) and app.roster.alien_seed == 7 and app.roster.variants.get("threat") == seeds[3]
		and app._enemy_seed.text == "7", "generated roster loads with its variants")
	app.reset_alien_slot(3)
	check(not app.roster.variants.has("threat"), "RESET SLOT goes back to the seed's own shape")
	(app._frames_toggle as Button).button_pressed = false
	# Generated enemies in a galaxy export, plus the mini-boss atlas.
	app.set_galaxy_style(app._galaxy_styles[0].duplicate(true))
	app._galaxy_count.text = "3"
	app._index.text = "61"
	app._output.select(app._output.get_item_index(2))
	var adir := dir.path_join("galaxy_aliens")
	app.export_folder = adir
	app.set_mode(app.Mode.GALAXY)
	while app._galaxy_running:
		await process_frame
	check(app._galaxy_rosters.size() == 3 and app._galaxy_rosters.all(func(r): return r.is_generated()), "galaxy cards use generated rosters")
	check(app._galaxy_cells[0].enemies.get_child_count() == 5, "galaxy cards show 5 generated regulars")
	var ares: Array = await app.export_galaxy()
	check(ares.size() == 3 and ares.all(func(r): return r.has("enemy_files") and r.enemy_files.size() == 5), "galaxy export writes generated enemies")
	check(FileAccess.file_exists(adir.path_join("mini_bosses.png")) and FileAccess.file_exists(adir.path_join("mini_boss_hitboxes.txt")), "galaxy export writes the mini-boss atlas")
	app._index.text = "61"
	app.open_galaxy_planet(2)
	check(app.roster.is_generated() and app.roster.alien_seed == app._galaxy_rosters[2].alien_seed and app.roster.galaxy_seed == app.galaxy.galaxy_seed,
		"opening a galaxy planet shows its generated enemies")
	app.export_folder = dir

	# Built-in enemy library (a git-ignored local copy, so only when present).
	app.set_enemy_source(&"library")
	check(app._library_box.visible and not app.roster.is_generated(), "SPRITE LIBRARY switches to recoloured designs")
	if not ResourceLoader.list_directory(app.BUILT_IN_ENEMIES).is_empty():
		check(app.set_enemy_folder("") > 0 and app._enemy_folder_label.text.begins_with("BUILT-IN"), "built-in enemy library is used by default")

	# ENEMY tab on the original fixture sprites.
	var fixtures := ProjectSettings.globalize_path("res://tools/fixtures/enemies")
	check(app.set_enemy_folder(fixtures) == 11, "enemy folder with 11 fixture designs")
	app.set_mode(app.Mode.PLANET)
	await _frames(3)
	check(app._enemy_strip.is_visible_in_tree() and not app._enemy_empty_note.visible, "the roster shows under the planet")
	check(app._enemy_cells.size() == 10 and app._enemy_cells.all(func(c): return c.rect.texture != null), "10 enemy cells with sprites")
	var elite_before: String = app.roster.elite[1]
	app.swap_enemy(6, 1)
	check(app.roster.elite[1] != elite_before, "clicking an elite swaps it")
	app.swap_enemy(6, -1)
	check(app.roster.elite[1] == elite_before, "right-click swaps it back")
	(app._enemy_sliders["hue"] as HSlider).value = 0.9
	(app._enemy_sliders["unify"] as HSlider).value = 1.0
	await create_timer(0.3).timeout
	check(is_equal_approx(app.roster.hue, 0.9) and is_equal_approx(app.roster.unify, 1.0), "enemy sliders set the roster")
	var cell_img: Image = (app._enemy_cells[5].rect.texture as ImageTexture).get_image()
	check(absf(wrapf(PixelGenRecolor.accent_hue_of(cell_img) - 0.9, -0.5, 0.5)) < 0.02, "enemy cells show the new colour")
	app._index.text = "21"
	app._name.text = "planet_{n}"
	var efiles: PackedStringArray = app.export_enemies()
	check(efiles.size() == 4 and FileAccess.file_exists(dir.path_join("planet_21_regular_enemy.png")), "EXPORT ENEMIES writes the sheets + roster")
	check(app.save_roster(dir.path_join("mine.roster.tres")) == OK, "roster saves")
	app._enemy_seed.text = "999"
	app._new_roster()
	check(app.load_roster(dir.path_join("mine.roster.tres")) and app.roster.elite[1] == elite_before and is_equal_approx(app.roster.hue, 0.9), "roster loads")
	app.match_planet_colour()
	check(app.roster.recolor, "match planet colour turns recolouring on")

	# GALAXY with enemies: each planet gets its enemy sheets; opening a planet shows its roster.
	app.set_galaxy_style(app._galaxy_styles[2].duplicate(true))
	app._galaxy_count.text = "3"
	app._index.text = "41"
	app._output.select(app._output.get_item_index(2))
	var edir := dir.path_join("galaxy_enemies")
	app.export_folder = edir
	app.set_mode(app.Mode.GALAXY)
	while app._galaxy_running:
		await process_frame
	var gres: Array = await app.export_galaxy()
	check(gres.size() == 3 and gres.all(func(r): return r.has("enemy_files") and r.enemy_files.size() == 4), "galaxy export writes each planet's enemies")
	check(FileAccess.file_exists(edir.path_join("planet_43_mini_boss.png")), "galaxy enemies named after the planets")
	app._index.text = "41"
	app.open_galaxy_planet(1)
	var expected_roster: PixelGenEnemyRoster = app.galaxy.enemy_rosters(app.library, 2)[1]
	check(app.roster.elite == expected_roster.elite and is_equal_approx(app.roster.hue, expected_roster.hue), "opening a galaxy planet shows its enemies")
	app.export_folder = dir
	app.set_enemy_source(&"generated")
	check(app.roster.is_generated(), "back to generated enemies")
	# PART KIT: generated enemies from the drawn part kit (a local folder, so
	# only when present) or painted.
	if app.AlienKit.available():
		check(app.roster.style == &"kit" and app._style_toggle.button_pressed, "generated enemies use the part kit when there is one")
		var kit_grunt: Image = app._roster_image(app.roster, "alien/grunt")
		app.set_enemy_style(&"painted")
		check(app.roster.style == &"painted" and not app._style_toggle.button_pressed
			and app._roster_image(app.roster, "alien/grunt").get_data() != kit_grunt.get_data(), "PART KIT off paints them")
		app.set_enemy_style(&"kit")
		check(app.roster.style == &"kit" and app._roster_image(app.roster, "alien/grunt").get_data() == kit_grunt.get_data(), "PART KIT on again")
	else:
		check(app._style_toggle.disabled, "no part kit: the PART KIT toggle is off")

	# Type list: one folding section per group; showing a type unfolds its group.
	check(app._type_sections.size() == PixelGenRegistry.PLANET_GROUPS.size(), "type list has %d group sections" % app._type_sections.size())
	var star_index: int = app.generators.find(PixelGenRegistry.find(&"planet.star"))
	var star_section: VBoxContainer = app._type_buttons[star_index].get_parent()
	app._fold(star_section, false)
	app.select_type(star_index)
	check(star_section.visible and app._type_buttons[star_index].button_pressed, "picking a star unfolds STARS")
	app.select_type(0)

	# Layout: nothing spills out of its column, the export sheet opens and closes.
	app.set_mode(app.Mode.PLANET)
	await _frames(3)
	var center: Control = app._center_planet.get_parent()
	check(app._center_planet.size.x <= center.size.x + 1, "planet column fits its space (%d <= %d)" % [app._center_planet.size.x, center.size.x])
	app.open_export()
	check(app._sheet.visible and app._batch_row.visible, "export sheet opens in PLANET mode with HOW MANY")
	app.close_export()
	app.set_mode(app.Mode.GALAXY)
	app.open_export()
	check(app._sheet.visible and not app._batch_row.visible, "export sheet in GALAXY mode has no HOW MANY")
	app.close_export()
	check(not app._sheet.visible, "export sheet closes")
	app.set_mode(app.Mode.ALIENS)
	await _frames(3)
	var aliens_center: Control = app._center_aliens.get_parent()
	var cells_fit := true
	for c in app._alien_cells:
		cells_fit = cells_fit and c.card.position.x >= 0 and c.card.position.x + c.card.size.x <= app._alien_grid.size.x + 1
	check(app._center_aliens.size.x <= aliens_center.size.x + 1 and cells_fit, "ALIENS grid fits its column")
	app.set_mode(app.Mode.PLANET)

	# HALO / RINGS switches: the frame grows, presets keep them, ringed types can't add rings.
	app.select_type(app.generators.find(PixelGenRegistry.find(&"planet.desert")))
	(app._extra_buttons["halo"] as Button).button_pressed = true
	await _frames(2)
	check(app.params.extras.has("halo") and app._viewport.size == Vector2i(130, 130), "HALO switch adds the halo (frame %s)" % app._viewport.size)
	(app._extra_buttons["rings"] as Button).button_pressed = true
	await _frames(2)
	check(app._viewport.size == Vector2i(300, 300), "RINGS switch adds rings (frame %s)" % app._viewport.size)
	(app._extra_buttons["moons"] as Button).button_pressed = true
	await _frames(2)
	check(app.params.extras.has("moons") and app._viewport.size == Vector2i(300, 300), "MOONS switch adds moons inside the ring frame")
	(app._extra_buttons["moons"] as Button).button_pressed = false
	(app._extra_buttons["aurora"] as Button).button_pressed = true
	await _frames(2)
	check(app.params.extras.has("aurora") and app.planet_node.get_layer_rect("Aurora") != null, "AURORA switch adds the aurora")
	(app._extra_buttons["aurora"] as Button).button_pressed = false
	(app._extra_buttons["shield"] as Button).button_pressed = true
	await _frames(2)
	check(app.params.extras.has("shield") and app.planet_node.get_layer_rect("Shield") != null, "SHIELD switch adds the shield")
	(app._extra_buttons["shield"] as Button).button_pressed = false
	var extras_preset := OS.get_user_data_dir().path_join("smoke_extras" + app.PRESET_EXT)
	app.save_preset(extras_preset)
	app.select_type(0)
	check(app.params.extras.is_empty() and not (app._extra_buttons["halo"] as Button).button_pressed, "a new type starts without extras")
	app.load_preset(extras_preset)
	check(Array(app.params.extras) == ["halo", "rings"] and (app._extra_buttons["rings"] as Button).button_pressed, "presets keep the extras")
	app.select_type(app.generators.find(PixelGenRegistry.find(&"planet.gas_giant_2")))
	check((app._extra_buttons["rings"] as Button).disabled and not (app._extra_buttons["halo"] as Button).disabled, "gas giant 2 has its own ring: RINGS is off")
	DirAccess.remove_absolute(extras_preset)
	app.select_type(0)

	# Settings are remembered in the test settings file, not the user's.
	app._save_settings()
	var cfg := ConfigFile.new()
	check(cfg.load("user://test_settings.cfg") == OK and cfg.get_value("export", "folder") == dir, "settings saved to the test file")

	print("app_smoke: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
