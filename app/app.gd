extends Control
## PixelPlanets: the standalone generator app.
##
## Two modes, switched in the top bar:
##   PLANET  pick a type on the left; the planet is in the middle with its seed bar
##           and its enemy roster underneath (click an enemy to swap it); the
##           inspector on the right has LOOK, COLOURS, ENEMIES, SHAPE and PRESET.
##   GALAXY  pick a style on the left and set the galaxy up; the middle shows the
##           galaxy as cards (planet + its enemies); the inspector shows the
##           selected planet, which opens in PLANET mode with one click.
##   ALIENS  the current planet's enemies: generated from a seed (or picked from
##           a sprite library and recoloured), shown large; click a slot to pick
##           one of its variants. Its source, seed, family and colours apply
##           everywhere: under the planet, on the galaxy cards and in exports.
## EXPORT… (top right) opens a sheet with output, name, folder, enemies and batch.
## Everything renders through the pixelgen core (addons/pixelgen), so what you
## export is exactly what a saved preset re-bakes.
##
## Run with  -- --selftest  to check an exported build without the UI.

const THEME := preload("res://GUI/Theme.tres")
const STARS := preload("res://stars.png")
const STAR_PARTICLES := preload("res://GUI/StarParticles.tres")
const SETTINGS_PATH := "user://settings.cfg"
## The app is drawn on this canvas, scaled up by a whole number to fit the screen.
const BASE_SIZE := Vector2i(1280, 800)
const PRESET_EXT := ".pixelgen.tres"
## Empty enemy folder = this built-in copy (packed into the app when present).
const BUILT_IN_ENEMIES := "res://enemy_library"

const BACKGROUND_SHADER := """
shader_type canvas_item;
uniform vec2 offset = vec2(0.0);
float rand(vec2 coord) { return fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) * 43758.5453); }
vec2 rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}
void fragment() {
	vec2 uv = rotate(UV, TIME * 0.2);
	vec4 col = vec4(1.0) + rand(UV + vec2(TIME * 0.0000001, 0.0)) * 0.03;
	col = col * vec4(
		abs(sin(uv.x * cos(offset.x) + TIME * 0.105)),
		abs(sin((cos(uv.x + uv.y) + cos(offset.x + offset.y) + TIME * 0.059))),
		abs(cos(uv.y * sin(offset.y) + TIME * 0.0253)),
		1.0);
	COLOR = col;
}
"""

enum Mode { PLANET, GALAXY, ALIENS }
enum Output { ARKERION_SHEET, GRID_SHEET, PNG, GIF }
const OUTPUT_NAMES := {
	Output.ARKERION_SHEET: "ARKERION SHEET (50X3)",
	Output.GRID_SHEET: "SPRITE SHEET",
	Output.PNG: "PNG (FIRST FRAME)",
	Output.GIF: "GIF",
}
const ENEMY_SLOT_TITLES := ["Grunt", "Spreader", "Tank", "Threat", "Spice", "Elite 1", "Elite 2", "Elite 3", "Elite 4", "Mini-boss"]
## Role names of the 10 slots, as PixelGenAlienPlans uses them.
const SLOT_ROLES: Array[StringName] = [&"grunt", &"spreader", &"tank", &"threat", &"spice",
	&"elite_0", &"elite_1", &"elite_2", &"elite_3", &"mini_boss"]
## Short slot titles for the ALIENS grid (the cells are narrow).
const SLOT_SHORT := ["GRUNT", "SPREAD", "TANK", "THREAT", "SPICE", "ELITE 1", "ELITE 2", "ELITE 3", "ELITE 4", "MINI-BOSS"]
const AlienPlans := preload("res://addons/pixelgen/enemies/alien_plans.gd")
const AlienKit := preload("res://addons/pixelgen/enemies/alien_kit.gd")

# Colours of the interface (the planets bring their own).
const PANEL_BG := Color(0.02, 0.02, 0.06, 0.78)
const FIELD_BG := Color(0.0, 0.0, 0.0, 0.55)
const ACCENT := Color(0.98, 0.84, 0.36)
const DIM := Color(1, 1, 1, 0.55)
const INK := Color(0.05, 0.04, 0.09)

var generators: Array[PixelGenerator] = []
var gen: PixelGenerator
var params: PixelGenParams
var planet_node: Node2D
var baker: PixelGenFrameBaker
var busy := false
var mode := Mode.PLANET

## Where exports go. Remembered between runs.
var export_folder := ""
## Open the folder in Finder after an export (tests turn this off).
var reveal_exports := true
## Where settings are remembered. Tests point this elsewhere before adding the app to the tree.
var settings_path := SETTINGS_PATH
## Each seed picks its own palette (off = the planet's normal colours).
var palette_from_seed := false

# --- top bar, panels ----------------------------------------------------------
var _mode_buttons: Array[Button] = []
var _folder_button: Button
var _status: Label
var _left_planet: VBoxContainer
var _left_galaxy: VBoxContainer
var _center_planet: VBoxContainer
var _center_galaxy: Control
var _insp_planet: VBoxContainer
var _insp_galaxy: VBoxContainer

# --- PLANET mode ----------------------------------------------------------------
var _type_buttons: Array[Button] = []
## The folding group sections of the type list.
var _type_sections: Array[VBoxContainer] = []
var _viewport: SubViewport
var _preview_area: Control
var _preview: TextureRect
var _particles: GPUParticles2D
var _seed: LineEdit
var _from_seed: Button
var _pixels: LineEdit
var _rotation: HSlider
var _dither: Button
var _extra_buttons := {}
var _color_flow: HFlowContainer
var _layer_flow: HFlowContainer
var _color_popup: PopupPanel
var _color_picker: ColorPicker
var _editing_color := -1
var _colors_dialog: AcceptDialog
var _colors_text: TextEdit
var _tune_box: VBoxContainer

# --- enemies --------------------------------------------------------------------
## Folder with enemy sprites (see PixelGenSpriteLibrary); "" = built-in. Remembered.
var enemy_folder := ""
var library := PixelGenSpriteLibrary.new()
var recolor_gen := PixelGenRecolor.new(library)
var roster: PixelGenEnemyRoster
var _enemy_strip: Control
var _enemy_cells: Array[Dictionary] = []
var _enemy_empty_note: Label
var _enemy_folder_label: Label
var _enemy_seed: LineEdit
var _enemy_recolor: Button
var _enemy_sliders := {}
var _enemy_timer: Timer
var _strip_title: Label
var _planet_enemies_hint: Label

# --- ALIENS mode ----------------------------------------------------------------------
## &"generated" (procedural, PixelGenAlienPlans) or &"library" (recoloured sprites). Remembered.
var enemy_source := &"generated"
## Generated rosters: 2 = regular sheets with the firing row. Remembered.
var enemy_frames := 1
## Generated enemies: &"kit" (from the part kit, when there is one) or &"painted".
var enemy_style := &"kit"
var _style_toggle: Button
var _left_aliens: VBoxContainer
var _center_aliens: Control
var _insp_aliens: VBoxContainer
var _source_buttons: Array[Button] = []
var _family: OptionButton
var _frames_toggle: Button
var _library_box: VBoxContainer
var _library_colours: VBoxContainer
var _alien_grid: Control
var _alien_cells: Array[Dictionary] = []
var _alien_selected := 0
var _variant_title: Label
var _variant_box: HFlowContainer
var _variant_page := 0
var _alien_info: Label
var _anim_timer: Timer
var _anim_frame := 0
## Rendered enemy sprites, keyed by roster state + slot + frame (see _roster_image).
var _image_cache := {}

# --- GALAXY mode --------------------------------------------------------------------
var galaxy: PixelGenGalaxyStyle
var _galaxy_styles: Array[PixelGenGalaxyStyle] = []
var _galaxy_baker: PixelGenFrameBaker
var _galaxy_grid: Control
var _galaxy_params: Array[PixelGenParams] = []
var _galaxy_rosters: Array[PixelGenEnemyRoster] = []
var _galaxy_cells: Array[Dictionary] = []
var _galaxy_selected := 0
var _galaxy_dirty := false
var _galaxy_running := false
var _style_buttons: Array[Button] = []
var _galaxy_seed: LineEdit
var _galaxy_count: LineEdit
var _galaxy_color: Button
var _galaxy_color_popup: PopupPanel
var _galaxy_sliders := {}
var _galaxy_from_type: Button
var _galaxy_types: VBoxContainer
var _selected_title: Label
var _selected_enemies: HBoxContainer

# --- export sheet ---------------------------------------------------------------------
var _sheet: Control
var _sheet_title: Label
var _output: OptionButton
var _grid_row: HBoxContainer
var _cols: LineEdit
var _rows: LineEdit
var _margin: LineEdit
var _gif_row: HBoxContainer
var _gif_frames: LineEdit
var _gif_seconds: LineEdit
var _arkerion_hint: Label
var _name: LineEdit
var _index: LineEdit
var _count: LineEdit
var _batch_row: HBoxContainer
var _sheet_folder: Label
var _with_enemies: Button
var _galaxy_enemies: Button # same switch as _with_enemies (kept for the tests and the galaxy export)
var _export_button: Button
var _batch_button: Button
var _progress: ProgressBar
var _cancel: Button
var _sheet_status: Label


func _ready() -> void:
	theme = _make_theme()
	get_window().content_scale_size = BASE_SIZE
	generators = PixelGenRegistry.of_category(&"planet")
	baker = PixelGenFrameBaker.new()
	add_child(baker)
	baker.progress.connect(func(done: int, total: int) -> void:
		_progress.max_value = total
		_progress.value = done)
	_galaxy_baker = PixelGenFrameBaker.new()
	add_child(_galaxy_baker)
	_galaxy_styles = PixelGenRegistry.galaxy_styles()
	galaxy = _galaxy_styles[0].duplicate(true) if not _galaxy_styles.is_empty() else PixelGenGalaxyStyle.new()
	_fit_window_to_screen()
	export_folder = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("PixelPlanets")
	if "--selftest" in OS.get_cmdline_user_args():
		settings_path = "user://selftest_settings.cfg"
	_load_settings()
	_build_background()
	_build_layout()
	randomize()
	_seed.text = str(randi() % 2147483647)
	select_type(0)
	set_enemy_folder(enemy_folder)
	_sync_galaxy_controls()
	set_mode(Mode.PLANET)
	resized.connect(_on_resized)
	_on_resized.call_deferred()
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest.call_deferred()


## Opens the window at the largest whole-number multiple of BASE_SIZE that fits
## the screen, so pixels stay crisp (2x on a Retina MacBook). Inside the editor's
## game panel the editor decides the size; scaling is then fractional so the
## window is always filled.
func _fit_window_to_screen() -> void:
	get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if OS.has_feature("web") or Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var room := usable.size - Vector2i(64, 64 + int(48 * DisplayServer.screen_get_scale(screen)))
	var factor: int = max(1, min(room.x / BASE_SIZE.x, room.y / BASE_SIZE.y))
	var window_size := BASE_SIZE * factor
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_position(usable.position + (usable.size - window_size) / 2)


# =============================================================================
# Theme and small building blocks
# =============================================================================

func _make_theme() -> Theme:
	var t := THEME.duplicate(true) as Theme
	for type in ["Button", "Label", "LineEdit", "OptionButton", "PopupMenu", "TextEdit", "CheckBox"]:
		t.set_font_size("font_size", type, 16)
	t.set_stylebox("normal", "Label", StyleBoxEmpty.new())
	t.set_color("font_color", "Label", Color.WHITE)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _box(Color(1, 1, 1, 0.07), 6, 4))
		t.set_stylebox("hover", type, _box(Color(1, 1, 1, 0.18), 6, 4))
		t.set_stylebox("pressed", type, _box(ACCENT, 6, 4))
		t.set_stylebox("hover_pressed", type, _box(ACCENT.lightened(0.2), 6, 4))
		t.set_stylebox("disabled", type, _box(Color(1, 1, 1, 0.03), 6, 4))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color.WHITE)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_focus_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.3))
	var field := _box(FIELD_BG, 6, 4)
	field.border_color = Color(1, 1, 1, 0.14)
	field.set_border_width_all(1)
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = ACCENT
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field_focus)
	t.set_stylebox("normal", "TextEdit", field)
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.06, 0.05, 0.12), 6, 6))
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_stylebox("hover", "PopupMenu", _box(ACCENT, 4, 2))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL_BG, 10, 10))
	return t


func _box(color: Color, margin_x := 0, margin_y := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.content_margin_left = margin_x
	s.content_margin_right = margin_x
	s.content_margin_top = margin_y
	s.content_margin_bottom = margin_y
	return s


func _label(text: String, dim := false) -> Label:
	var l := Label.new()
	l.text = text
	if dim:
		l.modulate = DIM
	return l


func _hint(text: String) -> Label:
	var l := _label(text, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, on_pressed: Callable, tooltip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tooltip
	b.pressed.connect(on_pressed)
	return b


## An ON/OFF switch.
func _toggle(on: bool, on_toggled: Callable, on_text := "ON", off_text := "OFF") -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.button_pressed = on
	b.text = on_text if on else off_text
	b.toggled.connect(func(pressed: bool) -> void:
		b.text = on_text if pressed else off_text
		on_toggled.call(pressed))
	return b


func _number(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size.x = 56
	return e


func _hbox(controls: Array, separation := 6) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	for c in controls:
		if c is Button or c is LineEdit or c is HSlider or c is OptionButton:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(c)
	return box


## "LABEL   [control]" on one line.
func _row(title: String, control: Control, label_width := 130) -> HBoxContainer:
	var l := _label(title, true)
	l.custom_minimum_size.x = label_width
	l.clip_text = true
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(l)
	row.add_child(control)
	return row


## A folding section: a header button, then a box for its rows.
func _section(parent: VBoxContainer, title: String, open := true) -> VBoxContainer:
	var head := Button.new()
	head.focus_mode = Control.FOCUS_NONE
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.text = ("- " if open else "+ ") + title
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		head.add_theme_stylebox_override(state, _box(Color(1, 1, 1, 0.0 if state == "normal" else 0.08), 0, 4))
	head.add_theme_color_override("font_color", ACCENT)
	head.add_theme_color_override("font_hover_color", ACCENT)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	body.visible = open
	head.pressed.connect(func() -> void: _fold(body, not body.visible))
	body.set_meta("head", head)
	body.set_meta("title", title)
	parent.add_child(head)
	parent.add_child(body)
	return body


## Opens or closes a section made by _section.
func _fold(body: VBoxContainer, open: bool) -> void:
	body.visible = open
	(body.get_meta("head") as Button).text = ("- " if open else "+ ") + String(body.get_meta("title"))


## Label, slider and value on one line.
func _slider_row(title: String, min_value: float, max_value: float, step: float, value: float,
		on_change: Callable, label_width := 130) -> HBoxContainer:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.value = value
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shown := _label(_fmt(value, TYPE_INT if step >= 1.0 else TYPE_FLOAT))
	shown.custom_minimum_size.x = 54
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void:
		shown.text = _fmt(v, TYPE_INT if step >= 1.0 else TYPE_FLOAT)
		on_change.call(v))
	var row := _row(title, slider, label_width)
	row.add_child(shown)
	return row


func _fmt(v: Variant, type: int) -> String:
	return str(int(v)) if type == TYPE_INT else ("%.3f" % float(v)).rstrip("0").rstrip(".")


func _swatch_box(color: Color, border := Color.BLACK) -> StyleBoxFlat:
	var box := _box(color)
	box.border_color = border
	box.set_border_width_all(1)
	return box


# =============================================================================
# Layout
# =============================================================================

func _build_background() -> void:
	var bg := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BACKGROUND_SHADER
	bg.material = mat
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.83)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_particles = GPUParticles2D.new()
	var pmat := CanvasItemMaterial.new()
	pmat.particles_animation = true
	pmat.particles_anim_h_frames = 11
	pmat.particles_anim_v_frames = 1
	_particles.material = pmat
	_particles.process_material = STAR_PARTICLES.duplicate()
	_particles.texture = STARS
	_particles.amount = 90
	_particles.lifetime = 50.0
	_particles.preprocess = 50.0
	_particles.modulate = Color(1, 1, 1, 0.5)
	add_child(_particles)


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	root.add_child(_build_top_bar())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	body.add_child(_build_left())
	body.add_child(_build_center())
	body.add_child(_build_right())

	var status_bar := PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _box(PANEL_BG, 10, 4))
	_status = _label("READY.", true)
	_status.clip_text = true
	status_bar.add_child(_status)
	root.add_child(status_bar)

	_build_export_sheet()
	_build_popups()


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _box(PANEL_BG, 10, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	var title := _label("PIXELPLANETS")
	title.add_theme_color_override("font_color", ACCENT)
	row.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.x = 20
	row.add_child(gap)
	var group := ButtonGroup.new()
	for i in 3:
		var b := Button.new()
		b.text = ["PLANET", "GALAXY", "ALIENS"][i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 110
		b.pressed.connect(set_mode.bind(i))
		row.add_child(b)
		_mode_buttons.append(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_folder_button = _button("", _choose_folder, "Export folder: click to change")
	_folder_button.clip_text = true
	_folder_button.custom_minimum_size.x = 360
	row.add_child(_folder_button)
	var export := _button("EXPORT…", open_export, "Export the planet (or the galaxy) and its enemies")
	export.add_theme_color_override("font_color", ACCENT)
	export.custom_minimum_size.x = 130
	row.add_child(export)
	return bar


func _build_left() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 280
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	_left_planet = VBoxContainer.new()
	_left_planet.add_theme_constant_override("separation", 3)
	box.add_child(_left_planet)
	# One folding section per group (see PixelGenRegistry.PLANET_GROUPS).
	var group := ButtonGroup.new()
	_type_buttons.resize(generators.size())
	for entry in PixelGenRegistry.grouped(&"planet"):
		var members: Array = entry[2]
		# Folded at first; the group of the type on show opens (see _show_type_button).
		var sec := _section(_left_planet, "%s  %d" % [String(entry[1]).to_upper(), members.size()], false)
		sec.add_theme_constant_override("separation", 3)
		_type_sections.append(sec)
		for gen_in_group: PixelGenerator in members:
			var i := generators.find(gen_in_group)
			var b := Button.new()
			b.text = gen_in_group.get_display_name().to_upper()
			b.toggle_mode = true
			b.button_group = group
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(select_type.bind(i))
			sec.add_child(b)
			_type_buttons[i] = b

	_left_galaxy = VBoxContainer.new()
	_left_galaxy.add_theme_constant_override("separation", 5)
	box.add_child(_left_galaxy)
	_build_galaxy_settings(_left_galaxy)

	_left_aliens = VBoxContainer.new()
	_left_aliens.add_theme_constant_override("separation", 5)
	box.add_child(_left_aliens)
	_build_alien_settings(_left_aliens)
	return panel


func _build_center() -> Control:
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.clip_contents = true

	_center_planet = VBoxContainer.new()
	_center_planet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_planet.add_theme_constant_override("separation", 8)
	center.add_child(_center_planet)

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_preview_area = Control.new()
	_preview_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_area.resized.connect(_layout_preview)
	_center_planet.add_child(_preview_area)
	_preview = TextureRect.new()
	_preview.texture = _viewport.get_texture()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview.tooltip_text = "Drag to move the light"
	_preview.gui_input.connect(_on_preview_input)
	_preview_area.add_child(_preview)

	_seed = LineEdit.new()
	_seed.tooltip_text = "The seed decides the planet's shape (and its palette when SEED PALETTE is on)"
	_seed.text_submitted.connect(func(_t: String) -> void: _on_seed_changed())
	_seed.focus_exited.connect(_on_seed_changed)
	_from_seed = _toggle(palette_from_seed, func(on: bool) -> void:
		palette_from_seed = on
		_save_settings()
		if on:
			_set_colors(_seed_palette()), "SEED PALETTE: ON", "SEED PALETTE: OFF")
	_from_seed.tooltip_text = "Let every seed pick its own colours"
	var seed_bar := HBoxContainer.new()
	seed_bar.add_theme_constant_override("separation", 6)
	seed_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var seed_label := _label("SEED", true)
	_seed.custom_minimum_size.x = 170
	var rand := _button("NEW", func() -> void:
		_seed.text = str(randi() % 2147483647)
		_on_seed_changed(), "A random seed")
	_from_seed.custom_minimum_size.x = 230
	for c in [seed_label, _seed, rand, _from_seed]:
		seed_bar.add_child(c)
	_center_planet.add_child(seed_bar)

	_strip_title = _label("ENEMIES", true)
	_strip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_planet.add_child(_strip_title)
	_enemy_strip = Control.new()
	_enemy_strip.custom_minimum_size.y = 210
	_enemy_strip.resized.connect(_layout_enemies)
	_center_planet.add_child(_enemy_strip)
	_enemy_empty_note = _label("NO ENEMY DESIGNS. CHOOSE A FOLDER IN THE ALIENS TAB.", true)
	_enemy_empty_note.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_empty_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_empty_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_enemy_strip.add_child(_enemy_empty_note)

	_center_galaxy = Control.new()
	_center_galaxy.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(_center_galaxy)
	_galaxy_grid = Control.new()
	_galaxy_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_galaxy_grid.resized.connect(_layout_galaxy)
	_center_galaxy.add_child(_galaxy_grid)

	_center_aliens = VBoxContainer.new()
	_center_aliens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_aliens.add_theme_constant_override("separation", 8)
	center.add_child(_center_aliens)
	_alien_grid = Control.new()
	_alien_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_alien_grid.resized.connect(_layout_aliens)
	_center_aliens.add_child(_alien_grid)
	for i in SLOT_ROLES.size():
		_alien_cells.append(_make_alien_cell(i))
	var variants := PanelContainer.new()
	variants.add_theme_stylebox_override("panel", _box(PANEL_BG, 10, 8))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	variants.add_child(vbox)
	_variant_title = _label("", true)
	vbox.add_child(_hbox([_variant_title, _button("MORE", func() -> void:
		_variant_page += 1
		_refresh_variants(), "Other variants for this slot")]))
	_variant_box = HFlowContainer.new()
	_variant_box.add_theme_constant_override("h_separation", 6)
	_variant_box.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_variant_box)
	_center_aliens.add_child(variants)

	_enemy_timer = Timer.new()
	_enemy_timer.one_shot = true
	_enemy_timer.wait_time = 0.12
	_enemy_timer.timeout.connect(refresh_enemies)
	add_child(_enemy_timer)
	_anim_timer = Timer.new()
	_anim_timer.wait_time = 0.5
	_anim_timer.timeout.connect(func() -> void:
		_anim_frame = 1 - _anim_frame
		_show_alien_frames())
	add_child(_anim_timer)
	return center


func _build_right() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 400
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	_insp_planet = VBoxContainer.new()
	_insp_planet.add_theme_constant_override("separation", 4)
	box.add_child(_insp_planet)
	_build_look(_section(_insp_planet, "LOOK"))
	_build_colours(_section(_insp_planet, "COLOURS"))
	var enemies := _section(_insp_planet, "ENEMIES")
	_planet_enemies_hint = _hint("")
	enemies.add_child(_planet_enemies_hint)
	enemies.add_child(_button("OPEN ALIENS TAB", func() -> void: set_mode(Mode.ALIENS), "Source, seed, family, colours and variants"))
	_build_shape(_section(_insp_planet, "SHAPE", false))
	_build_preset(_section(_insp_planet, "PRESET", false))

	_insp_galaxy = VBoxContainer.new()
	_insp_galaxy.add_theme_constant_override("separation", 4)
	box.add_child(_insp_galaxy)
	var sel := _section(_insp_galaxy, "SELECTED PLANET")
	_selected_title = _label("")
	_selected_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel.add_child(_selected_title)
	_selected_enemies = HBoxContainer.new()
	_selected_enemies.add_theme_constant_override("separation", 4)
	sel.add_child(_selected_enemies)
	sel.add_child(_button("OPEN IN PLANET MODE", func() -> void: open_galaxy_planet(_galaxy_selected)))
	sel.add_child(_hint("Click a card to select it, double-click to open it."))

	_insp_aliens = VBoxContainer.new()
	_insp_aliens.add_theme_constant_override("separation", 4)
	box.add_child(_insp_aliens)
	_build_enemies(_insp_aliens)
	return panel


func _build_look(sec: VBoxContainer) -> void:
	_pixels = LineEdit.new()
	_pixels.text = "100"
	_pixels.tooltip_text = "Size of the planet in pixels (12 to 5000)"
	_pixels.text_submitted.connect(func(_t: String) -> void: _on_pixels_changed())
	_pixels.focus_exited.connect(_on_pixels_changed)
	sec.add_child(_row("PIXELS", _pixels))
	_rotation = HSlider.new()
	_rotation.max_value = 6.28
	_rotation.step = 0.01
	_rotation.focus_mode = Control.FOCUS_NONE
	_rotation.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rotation.value_changed.connect(func(v: float) -> void:
		params.custom_rotation = true
		params.rotation = v
		_apply())
	sec.add_child(_row("ROTATION", _rotation))
	_dither = _toggle(true, func(on: bool) -> void:
		params.dither = on
		_apply())
	sec.add_child(_row("DITHER", _dither))
	var extras := GridContainer.new()
	extras.columns = 2
	extras.add_theme_constant_override("h_separation", 6)
	extras.add_theme_constant_override("v_separation", 4)
	for spec in [["halo", "HALO", "An atmosphere glow around the planet"], ["rings", "RINGS", "Rings around the planet, tilted by the seed"], ["moons", "MOONS", "1 to 3 moons orbiting the planet"], ["aurora", "AURORA", "Rippling light round both poles"], ["shield", "SHIELD", "A hexagonal energy shield round the planet"]]:
		var extra: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = spec[2]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on: bool) -> void: set_extra(extra, on))
		extras.add_child(b)
		_extra_buttons[extra] = b
	sec.add_child(_row("EXTRAS", extras))
	_layer_flow = HFlowContainer.new()
	_layer_flow.add_theme_constant_override("h_separation", 6)
	_layer_flow.add_theme_constant_override("v_separation", 4)
	sec.add_child(_row("LAYERS", _layer_flow))


func _build_colours(sec: VBoxContainer) -> void:
	_color_flow = HFlowContainer.new()
	_color_flow.add_theme_constant_override("h_separation", 3)
	_color_flow.add_theme_constant_override("v_separation", 3)
	sec.add_child(_color_flow)
	sec.add_child(_hbox([
		_button("RANDOM", func() -> void:
			_from_seed.button_pressed = false
			_set_colors(gen.random_colors()), "A random palette"),
		_button("RESET", func() -> void:
			_from_seed.button_pressed = false
			_set_colors(gen.default_colors()), "The planet type's own colours"),
		_button("HEX…", _open_colors_dialog, "Copy or paste the colours as hex codes"),
	]))


## The ALIENS left panel: where enemies come from.
func _build_alien_settings(box: VBoxContainer) -> void:
	box.add_child(_label("ENEMIES FROM", true))
	var group := ButtonGroup.new()
	for spec in [[&"generated", "GENERATED", "New shapes from a seed, in Arkerion's style"],
			[&"library", "SPRITE LIBRARY", "Hand-made designs picked by seed and recoloured"]]:
		var b := Button.new()
		b.text = spec[1]
		b.tooltip_text = spec[2]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_enemy_source.bind(spec[0]))
		box.add_child(b)
		_source_buttons.append(b)
	_enemy_seed = LineEdit.new()
	_enemy_seed.text = "1"
	_enemy_seed.tooltip_text = "The roster seed: one seed is one set of enemies"
	_enemy_seed.text_submitted.connect(func(_t: String) -> void: _new_roster())
	box.add_child(_row("SEED", _hbox([_enemy_seed, _button("NEW", func() -> void:
		_enemy_seed.text = str(randi() % 2147483647)
		_new_roster(), "A new set of enemies")]), 70))
	_family = OptionButton.new()
	_family.focus_mode = Control.FOCUS_NONE
	_family.fit_to_longest_item = false
	_family.add_item("AUTO (PLANET)")
	_family.add_item("NONE")
	for g in PixelGenRegistry.PLANET_GROUPS:
		_family.add_item(String(PixelGenRegistry.PLANET_GROUPS[g]).to_upper())
	_family.tooltip_text = "Shapes follow a planet group (AUTO: the planet on show)"
	_family.item_selected.connect(func(_i: int) -> void:
		if roster and roster.is_generated():
			roster.family = _current_family()
			_queue_enemy_refresh())
	box.add_child(_row("FAMILY", _family, 70))
	_frames_toggle = _toggle(enemy_frames == 2, func(on: bool) -> void:
		enemy_frames = 2 if on else 1
		if roster:
			roster.frames = enemy_frames
		_save_settings()
		_show_alien_frames())
	_frames_toggle.tooltip_text = "Regular sheets get a second row: the pose Arkerion shows when an enemy fires (set the planet's anim_rows to 2)"
	box.add_child(_row("FIRING ROW", _frames_toggle, 150))
	_style_toggle = _toggle(enemy_style == &"kit", func(on: bool) -> void:
		set_enemy_style(&"kit" if on else &"painted"))
	_style_toggle.tooltip_text = "On: enemies are assembled from the drawn part kit (part_library). Off: painted from shapes"
	box.add_child(_row("PART KIT", _style_toggle, 150))
	_library_box = VBoxContainer.new()
	_library_box.add_theme_constant_override("separation", 5)
	box.add_child(_library_box)
	_enemy_folder_label = _label("", true)
	_enemy_folder_label.clip_text = true
	_enemy_folder_label.tooltip_text = "Where the enemy designs come from"
	_library_box.add_child(_row("DESIGNS", _enemy_folder_label, 90))
	_library_box.add_child(_hbox([
		_button("CHOOSE FOLDER", _choose_enemy_folder, "A folder laid out like Arkerion's assets/sprites/enemies"),
		_button("BUILT-IN", func() -> void:
			set_enemy_folder("")
			_save_settings(), "Use the built-in copy of Arkerion's enemies"),
	]))
	box.add_child(_hint("Click a slot to see its variants; click a variant to use it."))


## The ALIENS inspector: the selected slot, colours, roster files.
func _build_enemies(box: VBoxContainer) -> void:
	var sel := _section(box, "SELECTED")
	_alien_info = _label("")
	_alien_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel.add_child(_alien_info)
	sel.add_child(_button("RESET SLOT", func() -> void: reset_alien_slot(_alien_selected), "Back to the roster seed's own shape"))
	var col := _section(box, "COLOURS")
	var hue_row := _slider_row("HUE", 0.0, 1.0, 0.01, 0.0, func(v: float) -> void:
		roster.hue = v
		_queue_enemy_refresh())
	_enemy_sliders["hue"] = hue_row.get_child(1)
	col.add_child(hue_row)
	col.add_child(_button("MATCH PLANET COLOUR", match_planet_colour, "Use the planet's main colour as the enemy hue"))
	_library_colours = VBoxContainer.new()
	_library_colours.add_theme_constant_override("separation", 4)
	col.add_child(_library_colours)
	_enemy_recolor = _toggle(true, func(on: bool) -> void:
		roster.recolor = on
		_queue_enemy_refresh())
	_enemy_recolor.tooltip_text = "Off keeps the designs' own colours"
	_library_colours.add_child(_row("RECOLOUR", _enemy_recolor))
	for spec in [["body_tint", "METAL", 1.0], ["unify", "UNIFY", 1.0], ["saturation", "SATURATION", 2.0], ["brightness", "BRIGHTNESS", 2.0]]:
		var prop: String = spec[0]
		var row := _slider_row(spec[1], 0.0, spec[2], 0.01, 0.0, func(v: float) -> void:
			roster.set(prop, v)
			_queue_enemy_refresh())
		_enemy_sliders[prop] = row.get_child(1)
		_library_colours.add_child(row)
	(_enemy_sliders["unify"] as HSlider).tooltip_text = "Pulls multi-coloured designs onto one hue"
	var files := _section(box, "ROSTER")
	files.add_child(_hint("A roster file keeps these enemies, to make them again later."))
	files.add_child(_hbox([_button("SAVE ROSTER", _choose_save_roster), _button("LOAD ROSTER", _choose_load_roster)]))
	files.add_child(_button("EXPORT ENEMIES", func() -> void: export_enemies(), "Write Arkerion's enemy files for the planet's name into the export folder"))


func _build_shape(sec: VBoxContainer) -> void:
	sec.add_child(_hint("Every shader value of this planet type. Saved in presets."))
	sec.add_child(_button("RESET ALL", func() -> void:
		params.overrides.clear()
		_apply()
		_rebuild_tune()))
	_tune_box = VBoxContainer.new()
	_tune_box.add_theme_constant_override("separation", 2)
	sec.add_child(_tune_box)


func _build_preset(sec: VBoxContainer) -> void:
	sec.add_child(_hint("A preset keeps everything about this planet, to make it again later."))
	sec.add_child(_hbox([_button("SAVE PRESET", _choose_save_preset), _button("LOAD PRESET", _choose_load_preset)]))


func _build_galaxy_settings(box: VBoxContainer) -> void:
	box.add_child(_label("GALAXY STYLE", true))
	var group := ButtonGroup.new()
	for i in _galaxy_styles.size():
		var b := Button.new()
		b.text = _galaxy_styles[i].display_name.to_upper()
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(func() -> void: set_galaxy_style(_galaxy_styles[i].duplicate(true)))
		box.add_child(b)
		_style_buttons.append(b)
	if not _style_buttons.is_empty():
		_style_buttons[0].button_pressed = true

	var sec := _section(box, "GALAXY")
	_galaxy_seed = LineEdit.new()
	_galaxy_seed.text_submitted.connect(func(_t: String) -> void: _on_galaxy_seed_changed())
	_galaxy_seed.focus_exited.connect(_on_galaxy_seed_changed)
	sec.add_child(_row("SEED", _galaxy_seed, 96))
	sec.add_child(_button("NEW GALAXY", func() -> void:
		_galaxy_seed.text = str(randi() % 2147483647)
		_on_galaxy_seed_changed(), "A random galaxy seed"))
	_galaxy_count = _number("10")
	_galaxy_count.text_submitted.connect(func(_t: String) -> void: refresh_galaxy())
	_galaxy_count.focus_exited.connect(refresh_galaxy)
	sec.add_child(_row("PLANETS", _galaxy_count, 96))
	_galaxy_color = Button.new()
	_galaxy_color.custom_minimum_size = Vector2(0, 20)
	_galaxy_color.focus_mode = Control.FOCUS_NONE
	_galaxy_color.tooltip_text = "The galaxy's colour"
	_galaxy_color.pressed.connect(func() -> void:
		_galaxy_color_popup.popup(Rect2i(Vector2i(_galaxy_color.get_screen_position()) + Vector2i(0, int(_galaxy_color.size.y)), Vector2i.ZERO)))
	sec.add_child(_row("COLOUR", _galaxy_color, 96))
	for spec in [["tint", "TINT", 1.0], ["hue_spread", "SPREAD", 0.5], ["saturation", "SATUR.", 2.0], ["brightness", "BRIGHT", 2.0]]:
		var prop: String = spec[0]
		var row := _slider_row(spec[1], 0.0, spec[2], 0.01, galaxy.get(prop), func(v: float) -> void:
			galaxy.set(prop, v)
			refresh_galaxy(), 96)
		_galaxy_sliders[prop] = row.get_child(1)
		sec.add_child(row)
	_galaxy_from_type = _toggle(true, func(on: bool) -> void:
		galaxy.start_from_type_colors = on
		refresh_galaxy(), "TYPE COLOURS", "SEED COLOURS")
	_galaxy_from_type.tooltip_text = "Start each palette from the planet type's own colours, or from its seed"
	sec.add_child(_galaxy_from_type)

	var types := _section(box, "PLANET TYPES", false)
	types.add_child(_hint("How often each type appears (0 = never)."))
	_galaxy_types = VBoxContainer.new()
	_galaxy_types.add_theme_constant_override("separation", 2)
	types.add_child(_galaxy_types)

	var foes := _section(box, "ENEMY COLOURS", false)
	for spec in [["enemy_tint", "METAL"], ["enemy_unify", "UNIFY"]]:
		var prop: String = spec[0]
		var row := _slider_row(spec[1], 0.0, 1.0, 0.01, galaxy.get(prop), func(v: float) -> void:
			galaxy.set(prop, v)
			refresh_galaxy(), 96)
		_galaxy_sliders[prop] = row.get_child(1)
		foes.add_child(row)

	var files := _section(box, "STYLE FILE", false)
	files.add_child(_hbox([_button("SAVE", _choose_save_style), _button("LOAD", _choose_load_style)]))


func _build_export_sheet() -> void:
	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.visible = false
	add_child(_sheet)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and not busy:
			close_export())
	_sheet.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.04, 0.03, 0.09, 0.97), 18, 14))
	panel.custom_minimum_size.x = 620
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	panel.add_child(box)

	_sheet_title = _label("EXPORT")
	_sheet_title.add_theme_color_override("font_color", ACCENT)
	box.add_child(_sheet_title)

	_output = OptionButton.new()
	_output.focus_mode = Control.FOCUS_NONE
	_output.fit_to_longest_item = false # 4.7 sizes items at the popup's font
	for o in OUTPUT_NAMES:
		_output.add_item(OUTPUT_NAMES[o], o)
	_output.item_selected.connect(func(_i: int) -> void:
		_update_output_rows()
		_save_settings())
	box.add_child(_row("OUTPUT", _output))
	_cols = _number("10")
	_rows = _number("6")
	_margin = _number("0")
	_grid_row = _row("GRID", _hbox([_label("COLS", true), _cols, _label("ROWS", true), _rows, _label("GAP", true), _margin]))
	box.add_child(_grid_row)
	_gif_frames = _number("60")
	_gif_seconds = _number("3")
	_gif_row = _row("GIF", _hbox([_label("FRAMES", true), _gif_frames, _label("SECONDS", true), _gif_seconds]))
	box.add_child(_gif_row)
	_arkerion_hint = _hint("50 × 3 frames, no gap: what Arkerion loads as planet_<id>.png.")
	box.add_child(_arkerion_hint)

	_name = LineEdit.new()
	_name.tooltip_text = "File name. {n} = the number, {seed}, {type}"
	_name.text_changed.connect(func(_t: String) -> void: _save_settings())
	_index = _number("21")
	_index.tooltip_text = "{n} for this export (the first planet of a galaxy or batch)"
	box.add_child(_row("NAME", _hbox([_name, _label("N", true), _index])))
	_sheet_folder = _label("")
	_sheet_folder.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	box.add_child(_row("FOLDER", _sheet_folder))
	box.add_child(_row("", _hbox([_button("CHOOSE", _choose_folder), _button("OPEN", func() -> void:
		DirAccess.make_dir_recursive_absolute(export_folder)
		OS.shell_open(export_folder))])))
	_with_enemies = _toggle(true, func(_on: bool) -> void: pass)
	_with_enemies.tooltip_text = "Also write <name>_regular_enemy.png, _elite_enemy.png and _mini_boss.png"
	_galaxy_enemies = _with_enemies
	box.add_child(_row("ENEMIES TOO", _with_enemies))
	_count = _number("1")
	_count.tooltip_text = "1 = this planet. More = this planet's settings on the next seeds; bad seeds are skipped"
	_batch_row = _row("HOW MANY", _count)
	box.add_child(_batch_row)

	var progress_row := HBoxContainer.new()
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 12
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.add_theme_stylebox_override("background", _box(Color(0, 0, 0)))
	_progress.add_theme_stylebox_override("fill", _box(ACCENT))
	_cancel = _button("CANCEL", func() -> void: baker.cancel())
	progress_row.add_child(_progress)
	progress_row.add_child(_cancel)
	progress_row.visible = false
	box.add_child(progress_row)
	_sheet_status = _hint("")
	box.add_child(_sheet_status)

	_export_button = _button("EXPORT", _export_from_sheet)
	_export_button.add_theme_color_override("font_color", ACCENT)
	_batch_button = _export_button
	box.add_child(_hbox([_button("CLOSE", close_export), _export_button]))

	_name.text = _setting("name", "planet_{n}")
	_output.select(_output.get_item_index(int(_setting("output", Output.ARKERION_SHEET))))
	_update_output_rows()
	_update_folder_labels()


func _build_popups() -> void:
	_color_popup = PopupPanel.new()
	_color_picker = ColorPicker.new()
	_color_picker.color_changed.connect(_on_picker_color_changed)
	_color_popup.add_child(_color_picker)
	add_child(_color_popup)

	_galaxy_color_popup = PopupPanel.new()
	var picker := ColorPicker.new()
	picker.edit_alpha = false
	picker.color_changed.connect(func(c: Color) -> void:
		galaxy.color = c
		_style_color_button()
		refresh_galaxy())
	_galaxy_color_popup.add_child(picker)
	_galaxy_color_popup.about_to_popup.connect(func() -> void: picker.color = galaxy.color)
	add_child(_galaxy_color_popup)

	_colors_dialog = AcceptDialog.new()
	_colors_dialog.title = "Colours (one hex code per line)"
	_colors_dialog.ok_button_text = "Apply"
	_colors_text = TextEdit.new()
	_colors_text.custom_minimum_size = Vector2(260, 220)
	var box := VBoxContainer.new()
	box.add_child(_colors_text)
	box.add_child(_hbox([
		_button("COPY", func() -> void: DisplayServer.clipboard_set(_colors_text.text)),
		_button("PASTE", func() -> void: _colors_text.text = DisplayServer.clipboard_get()),
	]))
	_colors_dialog.add_child(box)
	_colors_dialog.confirmed.connect(_apply_colors_text)
	add_child(_colors_dialog)


## Switches between PLANET and GALAXY mode.
func set_mode(new_mode: int) -> void:
	mode = new_mode
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(i == mode)
	var planet := mode == Mode.PLANET
	var galaxy_mode := mode == Mode.GALAXY
	var aliens := mode == Mode.ALIENS
	_left_planet.visible = planet
	_center_planet.visible = planet
	_insp_planet.visible = planet
	_left_galaxy.visible = galaxy_mode
	_center_galaxy.visible = galaxy_mode
	_insp_galaxy.visible = galaxy_mode
	_left_aliens.visible = aliens
	_center_aliens.visible = aliens
	_insp_aliens.visible = aliens
	if aliens:
		_anim_timer.start()
	else:
		_anim_timer.stop()
	if planet:
		refresh_enemies()
		_status.text = "PLANET MODE. DRAG ON THE PLANET TO MOVE THE LIGHT."
	elif aliens:
		refresh_enemies()
		_status.text = "ALIENS MODE. CLICK A SLOT FOR ITS VARIANTS."
	else:
		refresh_galaxy()


func _on_resized() -> void:
	_particles.position = size * 0.5
	(_particles.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(size.x * 0.5, size.y * 0.5, 1)
	_layout_preview()


func _layout_preview() -> void:
	if gen == null or params == null:
		return
	var frame := Vector2(gen.frame_size(params))
	var area := _preview_area.size
	# Whole screen pixels per planet pixel: half steps are crisp on a 2x window.
	var screen_factor: float = max(1.0, round(float(get_window().size.x) / BASE_SIZE.x))
	var s: float = max(1.0, floor(min(area.x / frame.x, area.y / frame.y) * screen_factor) / screen_factor)
	if area.x < frame.x or area.y < frame.y:
		s = min(area.x / frame.x, area.y / frame.y)
	_preview.size = frame * s
	_preview.position = ((area - _preview.size) * 0.5).floor()


# =============================================================================
# PLANET mode
# =============================================================================

## Shows planet type `index` with the current seed.
func select_type(index: int) -> void:
	_show_type_button(index)
	gen = generators[index]
	params = gen.make_params(int(_seed.text))
	params.size_px = clampi(int(_pixels.text), 12, 5000)
	params.dither = _dither.button_pressed
	if palette_from_seed:
		params.colors = _seed_palette()
	# A new type starts with its own rotation; don't show the old one.
	_rotation.set_value_no_signal(0.0)
	_rebuild_planet()
	_sync_family()


## Presses the type's button and unfolds its group if it was folded.
func _show_type_button(index: int) -> void:
	for i in _type_buttons.size():
		_type_buttons[i].set_pressed_no_signal(i == index)
	if index >= 0 and index < _type_buttons.size():
		var sec := _type_buttons[index].get_parent() as VBoxContainer
		if not sec.visible:
			_fold(sec, true)


## The index of the planet type on show.
func selected_type() -> int:
	return generators.find(gen)


## Switches an extra layer ("halo" or "rings") on or off for the current planet.
func set_extra(extra: String, on: bool) -> void:
	if params.extras.has(extra) == on:
		return
	if on:
		params.extras.append(extra)
	else:
		params.extras.remove_at(params.extras.find(extra))
	_rebuild_planet()


## (Re)creates the preview node and every control that depends on the generator.
func _rebuild_planet() -> void:
	if planet_node:
		planet_node.queue_free()
	planet_node = gen.create_node(params)
	planet_node.position = gen.frame_origin(params)
	_viewport.size = gen.frame_size(params)
	_viewport.add_child(planet_node)
	for extra in _extra_buttons:
		var b: Button = _extra_buttons[extra]
		var supported: bool = gen.has_method("supports_extra") and gen.supports_extra(StringName(extra))
		b.disabled = not supported
		b.set_pressed_no_signal(supported and params.extras.has(extra))
	_rebuild_colors()
	_rebuild_layers()
	_rebuild_tune()
	_layout_preview()


func _apply() -> void:
	gen.apply(planet_node, params)


func _seed_palette() -> PackedColorArray:
	return gen.random_colors(PixelGenSeedStream.new(params.random_seed).derive("palette"))


func _on_seed_changed() -> void:
	var value := int(_seed.text)
	if params == null or value == params.random_seed:
		return
	params.random_seed = value
	if palette_from_seed:
		_set_colors(_seed_palette())
	_apply()


func _on_pixels_changed() -> void:
	var value := clampi(int(_pixels.text), 12, 5000)
	_pixels.text = str(value)
	if value == params.size_px:
		return
	params.size_px = value
	_apply()
	planet_node.position = gen.frame_origin(params)
	_viewport.size = gen.frame_size(params)
	_layout_preview()


func _on_preview_input(event: InputEvent) -> void:
	var dragging: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if dragging:
		params.custom_light = true
		params.light = (event.position / _preview.size).clamp(Vector2.ZERO, Vector2.ONE)
		_apply()
		_color_popup.hide()


## Shows `p` in PLANET mode (its colours are kept, so SEED PALETTE goes off).
func _open_params(p: PixelGenParams, rebuild := true) -> void:
	gen = PixelGenRegistry.find(p.generator_id)
	_show_type_button(generators.find(gen))
	params = p
	_seed.text = str(params.random_seed)
	_pixels.text = str(params.size_px)
	_rotation.set_value_no_signal(params.rotation)
	_dither.set_pressed_no_signal(params.dither)
	_dither.text = "ON" if params.dither else "OFF"
	_from_seed.set_pressed_no_signal(false)
	_from_seed.text = "SEED PALETTE: OFF"
	palette_from_seed = false
	if rebuild:
		_rebuild_planet()
	_sync_family()


# --- colours ------------------------------------------------------------------

func _current_colors() -> PackedColorArray:
	return params.colors if not params.colors.is_empty() else gen.default_colors()


func _set_colors(colors: PackedColorArray) -> void:
	params.colors = colors
	_apply()
	_rebuild_colors()


func _rebuild_colors() -> void:
	for c in _color_flow.get_children():
		c.queue_free()
	var colors := _current_colors()
	for i in colors.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 24)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "#" + colors[i].to_html(false)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, _swatch_box(colors[i], Color.WHITE if state == "hover" else Color(0, 0, 0, 0.8)))
		b.pressed.connect(_edit_color.bind(i, b))
		_color_flow.add_child(b)


func _edit_color(index: int, button: Button) -> void:
	_editing_color = index
	_color_picker.color = _current_colors()[index]
	_color_popup.popup(Rect2i(Vector2i(button.get_screen_position()) + Vector2i(0, int(button.size.y)), Vector2i.ZERO))


func _on_picker_color_changed(color: Color) -> void:
	if _editing_color < 0:
		return
	var colors := _current_colors()
	colors[_editing_color] = color
	_from_seed.button_pressed = false
	params.colors = colors
	_apply()
	var b := _color_flow.get_child(_editing_color) as Button
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		(b.get_theme_stylebox(state) as StyleBoxFlat).bg_color = color


func _open_colors_dialog() -> void:
	_colors_text.text = "\n".join(Array(_current_colors()).map(func(c: Color) -> String: return "#" + c.to_html(false)))
	_colors_dialog.popup_centered()


func _apply_colors_text() -> void:
	var colors := PackedColorArray()
	for line in _colors_text.text.replace(",", "\n").split("\n", false):
		if Color.html_is_valid(line.strip_edges()):
			colors.append(Color.html(line.strip_edges()))
	var defaults := gen.default_colors()
	while colors.size() < defaults.size():
		colors.append(defaults[colors.size()])
	colors.resize(defaults.size())
	_from_seed.button_pressed = false
	_set_colors(colors)


# --- layers ---------------------------------------------------------------------

func _rebuild_layers() -> void:
	for c in _layer_flow.get_children():
		c.queue_free()
	for layer_name in gen.layer_names():
		var b := Button.new()
		b.text = layer_name.to_upper()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Show or hide this layer"
		b.button_pressed = not params.hidden_layers.has(layer_name)
		b.toggled.connect(func(on: bool) -> void:
			if on:
				params.hidden_layers.remove_at(params.hidden_layers.find(layer_name))
			else:
				params.hidden_layers.append(layer_name)
			_apply())
		_layer_flow.add_child(b)


# --- tuning ---------------------------------------------------------------------

func _rebuild_tune() -> void:
	for c in _tune_box.get_children():
		c.queue_free()
	var last_layer := ""
	for d in gen.describe_params():
		var key: String = d.name
		var layer_name := key.get_slice("/", 0)
		if layer_name != last_layer:
			last_layer = layer_name
			var header := _label(layer_name.to_upper())
			header.add_theme_color_override("font_color", ACCENT)
			_tune_box.add_child(header)
		var row := _tune_row(key, d, params.overrides.get(key, d["default"]))
		if row:
			_tune_box.add_child(row)


func _tune_row(key: String, d: Dictionary, value: Variant) -> Control:
	var title := key.get_slice("/", 1).to_lower().replace("_", " ")
	var set_value := func(v: Variant) -> void:
		params.set(PixelGenParams.TUNING_PREFIX + key, v)
		_apply()
	match d.type:
		TYPE_BOOL:
			return _row(title, _toggle(bool(value), set_value))
		TYPE_INT, TYPE_FLOAT:
			if d.hint == PROPERTY_HINT_RANGE:
				var parts: PackedStringArray = d.hint_string.split(",")
				var step := 1.0 if d.type == TYPE_INT else (float(parts[2]) if parts.size() > 2 else 0.001)
				return _slider_row(title, float(parts[0]), float(parts[1]), step, float(value), func(v: float) -> void:
					set_value.call(int(v) if d.type == TYPE_INT else v))
			var edit := _number(_fmt(value, d.type))
			edit.text_submitted.connect(func(t: String) -> void:
				set_value.call(int(t) if d.type == TYPE_INT else float(t)))
			return _row(title, edit)
	return null


# =============================================================================
# Enemies (shown under the planet; settings in the ENEMIES section)
# =============================================================================

## Points the app at a folder of enemy sprites; "" = the built-in library.
## A picked subfolder like ".../enemies/regular_enemy" means its parent.
## Returns the number of designs found.
func set_enemy_folder(folder: String) -> int:
	enemy_folder = folder
	var path := folder if not folder.is_empty() else BUILT_IN_ENEMIES
	var found := library.scan(path)
	if found == 0 and not folder.is_empty() and library.scan(folder.get_base_dir()) > 0:
		folder = folder.get_base_dir()
		enemy_folder = folder
		found = library.ids.size()
	if found == 0:
		library.ids = PackedStringArray()
		_enemy_folder_label.text = "NONE FOUND"
	elif folder.is_empty():
		_enemy_folder_label.text = "BUILT-IN · %d" % found
	else:
		_enemy_folder_label.text = "%s · %d" % [folder.get_file().to_upper(), found]
	_enemy_folder_label.tooltip_text = (folder if not folder.is_empty() else "Built-in copy of Arkerion's enemies") + " (%d designs)" % found
	_new_roster()
	return found


func _new_roster() -> void:
	if enemy_source == &"generated":
		var r := PixelGenEnemyRoster.generated(int(_enemy_seed.text), roster.hue if roster else 0.58, _current_family())
		r.frames = enemy_frames
		r.style = enemy_style
		set_roster(r)
		return
	var r := PixelGenEnemyRoster.pick(library, int(_enemy_seed.text)) if not library.ids.is_empty() else PixelGenEnemyRoster.new()
	if roster:
		for prop in ["recolor", "hue", "body_tint", "unify", "saturation", "brightness"]:
			r.set(prop, roster.get(prop))
	else:
		r.unify = 0.7
	set_roster(r)


## Generated enemies from the part kit (&"kit") or painted (&"painted").
## Keeps the roster's seed, family and slot choices; galaxy cards follow.
func set_enemy_style(style: StringName) -> void:
	enemy_style = style
	if roster and roster.is_generated():
		roster.style = style
	for r in _galaxy_rosters:
		if r.is_generated():
			r.style = style
	_sync_source_controls()
	_save_settings()
	_queue_enemy_refresh()
	if mode == Mode.GALAXY and not _galaxy_params.is_empty():
		_show_galaxy(_galaxy_params)


## Switches where enemies come from (&"generated" or &"library") and makes a
## new roster from the same seed. Galaxy cards follow.
func set_enemy_source(source: StringName) -> void:
	enemy_source = source
	_sync_source_controls()
	_new_roster()
	_save_settings()
	if not _galaxy_params.is_empty():
		_galaxy_rosters = _galaxy_rosters_for(_galaxy_params)
		if mode == Mode.GALAXY:
			_show_galaxy(_galaxy_params)


func _sync_source_controls() -> void:
	var generated := enemy_source == &"generated"
	for i in _source_buttons.size():
		_source_buttons[i].set_pressed_no_signal((i == 0) == generated)
	_library_box.visible = not generated
	_library_colours.visible = not generated
	_family.disabled = not generated
	_frames_toggle.disabled = not generated
	_style_toggle.disabled = not generated or not AlienKit.available()
	var kit_on := enemy_style == &"kit" and AlienKit.available()
	_style_toggle.set_pressed_no_signal(kit_on)
	_style_toggle.text = "ON" if kit_on else "OFF"
	_strip_title.text = "ENEMIES · CLICK TO OPEN IN ALIENS" if generated else "ENEMIES · CLICK TO SWAP"
	_strip_title.tooltip_text = "" if generated else "Left-click: next design for that slot. Right-click: previous one."
	_planet_enemies_hint.text = ("Generated enemies, roster seed %s." if generated else "Sprite library, roster seed %s.") % _enemy_seed.text \
		+ " Change them in the ALIENS tab."


## The planet group generated enemies follow: the FAMILY choice, or the planet
## on show for AUTO.
func _current_family() -> StringName:
	var i := _family.selected if _family else 0
	if i <= 0:
		return gen.get_group() if gen else &""
	if i == 1:
		return &""
	return PixelGenRegistry.PLANET_GROUPS.keys()[i - 2]


## With FAMILY on AUTO, generated enemies follow the planet on show.
func _sync_family() -> void:
	if roster and roster.is_generated() and _family and _family.selected == 0 and roster.family != _current_family():
		roster.family = _current_family()
		_queue_enemy_refresh()


## Shows `r` under the planet and in the ALIENS tab.
func set_roster(r: PixelGenEnemyRoster) -> void:
	roster = r
	if r.is_generated() != (enemy_source == &"generated"):
		enemy_source = &"generated" if r.is_generated() else &"library"
	if r.is_generated():
		_enemy_seed.text = str(r.alien_seed)
		enemy_frames = r.frames
		enemy_style = r.style
		_sync_source_controls()
		_frames_toggle.set_pressed_no_signal(r.frames == 2)
		_frames_toggle.text = "ON" if r.frames == 2 else "OFF"
		if r.family != _current_family():
			var keys := PixelGenRegistry.PLANET_GROUPS.keys()
			_family.select(1 if r.family == &"" else keys.find(r.family) + 2)
	_sync_source_controls()
	for prop in _enemy_sliders:
		var slider: HSlider = _enemy_sliders[prop]
		slider.set_value_no_signal(roster.get(prop))
		(slider.get_parent().get_child(2) as Label).text = _fmt(roster.get(prop), TYPE_FLOAT)
	_enemy_recolor.set_pressed_no_signal(roster.recolor)
	_enemy_recolor.text = "ON" if roster.recolor else "OFF"
	_variant_page = 0
	refresh_enemies()


func _queue_enemy_refresh() -> void:
	_enemy_timer.start()


## Whether `r` can draw slot `id` (generated rosters always can).
func _renderable(r: PixelGenEnemyRoster, id: String) -> bool:
	return r.is_generated() or library.has(id)


## One slot of roster `r` as an image, cached by everything that decides its pixels.
func _roster_image(r: PixelGenEnemyRoster, id: String, frame := 0) -> Image:
	var key := "%s|%s|%s|%d|%d|%.4f|%s|%d|%s|%s|%s|%.3f|%.3f|%.3f|%.3f|%s" % [r.source, r.style, id, frame, r.alien_seed, r.hue, r.family,
		r.galaxy_seed, r.mini_kind, r.variants, r.recolor, r.body_tint, r.unify, r.saturation, r.brightness, enemy_folder]
	if not _image_cache.has(key):
		if _image_cache.size() > 400:
			_image_cache.clear()
		_image_cache[key] = r.render(recolor_gen, id, frame)
	return _image_cache[key]


## Renders the roster into the strip under the planet and the ALIENS grid.
func refresh_enemies() -> void:
	if _enemy_strip == null or roster == null:
		return
	_enemy_empty_note.visible = not roster.is_generated() and library.ids.is_empty()
	var hue_colour := Color.from_hsv(roster.hue, 0.8, 0.9)
	(_enemy_sliders["hue"] as HSlider).add_theme_stylebox_override("slider", _box(hue_colour.darkened(0.3), 0, 3))
	var slots := roster.slots()
	while _enemy_cells.size() < ENEMY_SLOT_TITLES.size():
		var index := _enemy_cells.size()
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_STOP
		rect.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				if roster.is_generated():
					open_aliens(index)
				else:
					swap_enemy(index, 1 if e.button_index == MOUSE_BUTTON_LEFT else -1))
		_enemy_strip.add_child(rect)
		_enemy_cells.append({"rect": rect})
	for i in _enemy_cells.size():
		var rect: TextureRect = _enemy_cells[i].rect
		var cell: Dictionary = _alien_cells[i]
		cell.frames = []
		if i < slots.size() and _renderable(roster, slots[i][2]):
			var img := _roster_image(roster, slots[i][2])
			rect.texture = ImageTexture.create_from_image(img)
			rect.tooltip_text = "%s: %s" % [ENEMY_SLOT_TITLES[i], slots[i][2]]
			cell.frames = [rect.texture]
			if roster.is_generated() and i < 5:
				cell.frames.append(ImageTexture.create_from_image(_roster_image(roster, slots[i][2], 1)))
		else:
			rect.texture = null
			rect.tooltip_text = ""
	_layout_enemies()
	_show_alien_frames()
	select_alien_slot(_alien_selected)


## Two rows: the 5 regulars on top, the 4 elites and the mini-boss (bigger) below.
func _layout_enemies() -> void:
	var n := _enemy_cells.size()
	if n == 0:
		return
	var area := _enemy_strip.size
	var gap := 8.0
	var big: float = floor(min((area.x - gap * 4) / 5.0, (area.y - gap) * 0.58))
	var small: float = floor(min((area.x - gap * 4) / 5.0, area.y - gap - big))
	for i in n:
		var s := small if i < 5 else big
		var col := i if i < 5 else i - 5
		var row_y := 0.0 if i < 5 else small + gap
		var x0: float = floor((area.x - (s * 5 + gap * 4)) * 0.5)
		var rect: TextureRect = _enemy_cells[i].rect
		rect.size = Vector2(s, s)
		rect.position = Vector2(x0 + col * (s + gap), row_y)


## Swaps the design in slot `index` (0-4 regulars, 5-8 elites, 9 mini-boss).
## Library rosters only; generated rosters change slots through variants.
func swap_enemy(index: int, step := 1) -> void:
	if roster.is_generated() or library.ids.is_empty():
		return
	var kind := &"regular" if index < 5 else (&"elite" if index < 9 else &"mini_boss")
	roster.swap(library, kind, index if index < 5 else (index - 5 if index < 9 else 0), step)
	refresh_enemies()


## Sets the enemy hue to the current planet's main colour.
func match_planet_colour() -> void:
	var sum := Vector2.ZERO
	for c in _current_colors():
		sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * c.s * c.v
	if sum.length() > 0.0001:
		roster.hue = fposmod(sum.angle() / TAU, 1.0)
		roster.recolor = true
		set_roster(roster)


func _enemies_available() -> bool:
	return enemy_source == &"generated" or not library.ids.is_empty()


## Writes the roster's sheets and its .roster.tres (generated rosters also the
## mini-boss hitbox file). Returns the paths written.
func export_enemies() -> PackedStringArray:
	if busy or not _enemies_available() or OS.has_feature("web"):
		if not _enemies_available():
			_status.text = "CHOOSE AN ENEMY FOLDER FIRST."
		return PackedStringArray()
	var name := _file_name(int(_index.text), params.random_seed)
	roster.frames = enemy_frames
	var files := roster.export(recolor_gen, export_folder, name)
	_status.text = ("SAVED %s ENEMIES (%d FILES)" % [name.to_upper(), files.size()]) if files.size() >= 4 else "COULD NOT WRITE TO THE FOLDER."
	return files


# --- ALIENS mode -----------------------------------------------------------------------

func _make_alien_cell(index: int) -> Dictionary:
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.tooltip_text = ENEMY_SLOT_TITLES[index]
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			select_alien_slot(index))
	_alien_grid.add_child(card)
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rect)
	var title := _label(SLOT_SHORT[index], true)
	title.position = Vector2(6, 2)
	card.add_child(title)
	return {"card": card, "rect": rect, "frames": []}


## Regulars on top (64 px shown 1.5x), elites below (128 px shown 1x), the
## mini-boss in the third row; every cell has room for its title.
func _layout_aliens() -> void:
	var area := _alien_grid.size
	var gap := 8.0
	var title_h := 18.0
	var reg: float = clampf(floor((area.x - gap * 4) / 5.0), 48.0, 96.0)
	var big: float = clampf(floor((area.x - gap * 3) / 4.0), 64.0, 128.0)
	big = minf(big, floor((area.y - reg - title_h * 3 - gap * 2) / 2.0))
	for i in _alien_cells.size():
		var c: Dictionary = _alien_cells[i]
		var s := reg if i < 5 else big
		var n := 5 if i < 5 else 4
		var col := i if i < 5 else (i - 5 if i < 9 else 0)
		var y := 0.0 if i < 5 else (reg + title_h + gap if i < 9 else reg + big + title_h * 2 + gap * 2)
		var x0: float = floor((area.x - (s * n + gap * (n - 1))) * 0.5)
		var card: Panel = c.card
		card.position = Vector2(x0 + col * (s + gap), y)
		card.size = Vector2(s, s + title_h)
		(c.rect as TextureRect).position = Vector2(0, title_h)
		(c.rect as TextureRect).size = Vector2(s, s)


## Shows each ALIENS cell's current frame (regulars alternate with their firing
## pose when the firing row is on).
func _show_alien_frames() -> void:
	for i in _alien_cells.size():
		var c: Dictionary = _alien_cells[i]
		var frames: Array = c.frames
		var f := _anim_frame if enemy_frames == 2 and frames.size() > 1 else 0
		(c.rect as TextureRect).texture = frames[f] if not frames.is_empty() else null


## Selects slot `index` in the ALIENS grid and lists its variants.
func select_alien_slot(index: int) -> void:
	if index != _alien_selected:
		_variant_page = 0
	_alien_selected = clampi(index, 0, SLOT_ROLES.size() - 1)
	for i in _alien_cells.size():
		var style := _box(Color(1, 1, 1, 0.06))
		if i == _alien_selected:
			style.border_color = ACCENT
			style.set_border_width_all(2)
		(_alien_cells[i].card as Panel).add_theme_stylebox_override("panel", style)
	var role := SLOT_ROLES[_alien_selected]
	var size_px := 64 if _alien_selected < 5 else 128
	var info := "%s · %d PX" % [ENEMY_SLOT_TITLES[_alien_selected].to_upper(), size_px]
	if roster and roster.is_generated():
		var changed := roster.variants.has(String(role))
		info += "\nSHAPE SEED %d%s" % [roster.shape_seed(role), " (CHANGED)" if changed else ""]
		if role == &"mini_boss":
			var hit: Rect2i = _roster_image(roster, "alien/mini_boss").get_used_rect()
			info += "\n%s · HITBOX Rect2(%d, %d, %d, %d)" % [AlienPlans.mini_kind(roster.alien_seed, roster.alien_opts()).to_upper(),
				hit.position.x, hit.position.y, hit.size.x, hit.size.y]
		if roster.family != &"":
			info += "\nFAMILY %s" % String(PixelGenRegistry.PLANET_GROUPS.get(roster.family, roster.family)).to_upper()
	elif roster:
		var slots := roster.slots()
		info += "\n%s" % (slots[_alien_selected][2] if _alien_selected < slots.size() else "EMPTY")
	_alien_info.text = info
	_refresh_variants()


## The variants row: 8 choices for the selected slot (other shape seeds for a
## generated roster, other designs of the pool for a library roster).
func _refresh_variants() -> void:
	if _variant_box == null or roster == null or mode != Mode.ALIENS:
		return
	for c in _variant_box.get_children():
		c.queue_free()
	var role := SLOT_ROLES[_alien_selected]
	var big := _alien_selected >= 5
	var cell := 56.0 if not big else 60.0
	_variant_title.text = "VARIANTS · %s" % ENEMY_SLOT_TITLES[_alien_selected].to_upper()
	if roster.is_generated():
		var seeds := AlienPlans.variant_seeds(roster.alien_seed, role, roster.shape_seed(role), _variant_page)
		for k in seeds.size():
			var v := roster.duplicate(true) as PixelGenEnemyRoster
			v.frames = 1
			v.set_variant(role, seeds[k])
			_add_variant(_roster_image(v, "alien/" + role), cell, k == 0, func() -> void: pick_alien_variant(seeds[k]))
	elif not library.ids.is_empty():
		var kind := &"regular" if _alien_selected < 5 else (&"elite" if _alien_selected < 9 else &"mini_boss")
		var pool := library.ids_of(kind, PixelGenSpriteLibrary.ROLES[_alien_selected] if _alien_selected < 5 else &"")
		var current: String = roster.slots()[_alien_selected][2]
		var start := pool.find(current) + _variant_page * 7
		for k in mini(8, pool.size()):
			var id := pool[posmod(start + k, pool.size())]
			_add_variant(_roster_image(roster, id), cell, id == current, func() -> void:
				var step := posmod(pool.find(id) - pool.find(roster.slots()[_alien_selected][2]), pool.size())
				if step != 0:
					swap_enemy(_alien_selected, step))


func _add_variant(img: Image, cell: float, current: bool, on_pick: Callable) -> void:
	var b := Panel.new()
	b.custom_minimum_size = Vector2(cell, cell)
	var style := _box(Color(1, 1, 1, 0.06))
	if current:
		style.border_color = ACCENT
		style.set_border_width_all(2)
	b.add_theme_stylebox_override("panel", style)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.tooltip_text = "Current" if current else "Use this one"
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			on_pick.call())
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(img)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rect)
	_variant_box.add_child(b)


## Gives the selected slot of a generated roster the shape from `seed_value`.
func pick_alien_variant(seed_value: int) -> void:
	if roster == null or not roster.is_generated():
		return
	roster.set_variant(SLOT_ROLES[_alien_selected], seed_value)
	_variant_page = 0
	refresh_enemies()


## Puts slot `index` of a generated roster back to the roster seed's own shape.
func reset_alien_slot(index: int) -> void:
	if roster and roster.is_generated():
		roster.variants.erase(String(SLOT_ROLES[index]))
		refresh_enemies()


## Opens the ALIENS tab with slot `index` selected.
func open_aliens(index := 0) -> void:
	set_mode(Mode.ALIENS)
	select_alien_slot(index)


# =============================================================================
# GALAXY mode
# =============================================================================

func set_galaxy_style(style: PixelGenGalaxyStyle) -> void:
	galaxy = style
	for i in _style_buttons.size():
		_style_buttons[i].set_pressed_no_signal(_galaxy_styles[i].display_name == style.display_name)
	_sync_galaxy_controls()
	refresh_galaxy()


## Puts the style's values into the GALAXY controls (without triggering them).
func _sync_galaxy_controls() -> void:
	_galaxy_seed.text = str(galaxy.galaxy_seed)
	_style_color_button()
	for prop in _galaxy_sliders:
		var slider: HSlider = _galaxy_sliders[prop]
		slider.set_value_no_signal(galaxy.get(prop))
		(slider.get_parent().get_child(2) as Label).text = _fmt(galaxy.get(prop), TYPE_FLOAT)
	_galaxy_from_type.set_pressed_no_signal(galaxy.start_from_type_colors)
	_galaxy_from_type.text = "TYPE COLOURS" if galaxy.start_from_type_colors else "SEED COLOURS"
	for c in _galaxy_types.get_children():
		c.queue_free()
	var last_group := &"-"
	for g in generators:
		if g.get_group() != last_group:
			last_group = g.get_group()
			var header := _label(String(PixelGenRegistry.PLANET_GROUPS.get(last_group, "Other")).to_upper())
			header.add_theme_color_override("font_color", ACCENT)
			_galaxy_types.add_child(header)
		var id := g.get_id()
		var weight := 0.0
		for key in galaxy.planet_types:
			if StringName(key) == id:
				weight = float(galaxy.planet_types[key])
		_galaxy_types.add_child(_slider_row(g.get_display_name().to_upper(), 0, 5, 1, weight, func(v: float) -> void:
			for key in galaxy.planet_types.keys():
				if StringName(key) == id:
					galaxy.planet_types.erase(key)
			if v > 0:
				galaxy.planet_types[String(id)] = v
			refresh_galaxy(), 110))


func _style_color_button() -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		_galaxy_color.add_theme_stylebox_override(state, _swatch_box(galaxy.color, Color.WHITE if state == "hover" else Color.BLACK))


func _on_galaxy_seed_changed() -> void:
	if int(_galaxy_seed.text) != galaxy.galaxy_seed:
		galaxy.galaxy_seed = int(_galaxy_seed.text)
		refresh_galaxy()


## Works out the galaxy's planets (and their enemies) again and updates the
## cards. Calls made while it is busy are merged into one more pass.
func refresh_galaxy() -> void:
	_galaxy_dirty = true
	if _galaxy_running or galaxy == null:
		return
	_galaxy_running = true
	while _galaxy_dirty:
		_galaxy_dirty = false
		var count: int = clampi(int(_galaxy_count.text), 1, 60)
		var size_px: int = params.size_px if params else 100
		var result := await PixelGenExporter.galaxy_planets(_galaxy_baker, galaxy, count, size_px)
		if _galaxy_dirty or result.is_empty():
			continue
		_galaxy_rosters = _galaxy_rosters_for(result.params)
		_show_galaxy(result.params)
	_galaxy_running = false
	if mode == Mode.GALAXY:
		_status.text = ("%d PLANETS. CLICK A CARD TO SELECT IT, DOUBLE-CLICK TO OPEN IT." % _galaxy_params.size()) \
			if not _galaxy_params.is_empty() else "THIS STYLE HAS NO PLANET TYPES."


## Enemy rosters for the galaxy's planets, from the current enemy source.
func _galaxy_rosters_for(list: Array[PixelGenParams]) -> Array[PixelGenEnemyRoster]:
	if enemy_source == &"generated":
		var made := galaxy.alien_rosters(list)
		for r in made:
			r.frames = enemy_frames
			r.style = enemy_style
		return made
	return galaxy.enemy_rosters(library, list.size()) if not library.ids.is_empty() else []


func _show_galaxy(list: Array[PixelGenParams]) -> void:
	_galaxy_params = list
	while _galaxy_cells.size() > list.size():
		var cell: Dictionary = _galaxy_cells.pop_back()
		cell.card.queue_free()
		cell.viewport.queue_free()
	while _galaxy_cells.size() < list.size():
		_galaxy_cells.append(_make_galaxy_card(_galaxy_cells.size()))
	for i in list.size():
		var p := list[i]
		var g := PixelGenRegistry.find(p.generator_id)
		var cell := _galaxy_cells[i]
		if cell.gen != g:
			if cell.node:
				cell.node.queue_free()
			cell.node = g.create_node(p)
			cell.gen = g
			cell.viewport.add_child(cell.node)
		else:
			g.apply(cell.node, p)
		cell.viewport.size = g.frame_size(p)
		cell.node.position = g.frame_origin(p)
		cell.label.text = str(int(_index.text) + i)
		cell.card.tooltip_text = "%s · SEED %d" % [g.get_display_name().to_upper(), p.random_seed]
		var minis: HBoxContainer = cell.enemies
		for c in minis.get_children():
			c.queue_free()
		if i < _galaxy_rosters.size():
			var r := _galaxy_rosters[i]
			for slot in r.slots():
				var id: String = slot[2]
				if slot[0] == &"regular" and _renderable(r, id):
					var t := TextureRect.new()
					t.texture = ImageTexture.create_from_image(_roster_image(r, id))
					t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					t.custom_minimum_size = Vector2(22, 22)
					t.mouse_filter = Control.MOUSE_FILTER_IGNORE
					minis.add_child(t)
	_galaxy_selected = clampi(_galaxy_selected, 0, max(0, list.size() - 1))
	_layout_galaxy()
	_select_galaxy_card(_galaxy_selected)


func _make_galaxy_card(index: int) -> Dictionary:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click:
				open_galaxy_planet(index)
			else:
				_select_galaxy_card(index))
	_galaxy_grid.add_child(card)
	var rect := TextureRect.new()
	rect.texture = vp.get_texture()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rect)
	var number := _label("", true)
	number.position = Vector2(6, 2)
	card.add_child(number)
	var minis := HBoxContainer.new()
	minis.add_theme_constant_override("separation", 2)
	minis.alignment = BoxContainer.ALIGNMENT_CENTER
	minis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(minis)
	return {"viewport": vp, "card": card, "rect": rect, "label": number, "enemies": minis, "node": null, "gen": null}


func _layout_galaxy() -> void:
	var n := _galaxy_cells.size()
	if n == 0:
		return
	var area := _galaxy_grid.size
	var cols: int = clampi(ceili(sqrt(n * area.x / max(area.y, 1.0))), 1, n)
	var rows := ceili(float(n) / cols)
	var cell: Vector2 = Vector2(floor(area.x / cols), floor(area.y / rows))
	for i in n:
		var c: Dictionary = _galaxy_cells[i]
		var card: Panel = c.card
		card.position = Vector2(i % cols, i / cols) * cell + Vector2(4, 4)
		card.size = cell - Vector2(8, 8)
		var has_enemies := (c.enemies as HBoxContainer).get_child_count() > 0
		var strip_h := 28.0 if has_enemies else 0.0
		(c.rect as TextureRect).position = Vector2(6, 20)
		(c.rect as TextureRect).size = card.size - Vector2(12, 26 + strip_h)
		(c.enemies as HBoxContainer).position = Vector2(0, card.size.y - strip_h - 2)
		(c.enemies as HBoxContainer).size = Vector2(card.size.x, strip_h)


func _select_galaxy_card(index: int) -> void:
	if index >= _galaxy_cells.size():
		return
	_galaxy_selected = index
	for i in _galaxy_cells.size():
		var style := _box(Color(1, 1, 1, 0.06))
		if i == index:
			style.border_color = ACCENT
			style.set_border_width_all(2)
		(_galaxy_cells[i].card as Panel).add_theme_stylebox_override("panel", style)
	var p := _galaxy_params[index]
	var g := PixelGenRegistry.find(p.generator_id)
	_selected_title.text = "PLANET %d\n%s · SEED %d" % [int(_index.text) + index, g.get_display_name().to_upper(), p.random_seed]
	for c in _selected_enemies.get_children():
		c.queue_free()
	if index < _galaxy_rosters.size():
		var r := _galaxy_rosters[index]
		for slot in r.slots():
			if _renderable(r, slot[2]):
				var t := TextureRect.new()
				t.texture = ImageTexture.create_from_image(_roster_image(r, slot[2]))
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				t.custom_minimum_size = Vector2(30, 30) if slot[0] == &"regular" else Vector2(36, 36)
				_selected_enemies.add_child(t)


## Opens planet `index` of the galaxy in PLANET mode, numbered so that an export
## writes it under the same name the galaxy export would use; its enemies come too.
func open_galaxy_planet(index: int) -> void:
	if index >= _galaxy_params.size():
		return
	_index.text = str(int(_index.text) + index)
	_open_params(_galaxy_params[index].duplicate(true))
	if index < _galaxy_rosters.size():
		set_roster(_galaxy_rosters[index].duplicate(true))
	set_mode(Mode.PLANET)
	_status.text = "PLANET %s OF THE GALAXY. EXPORT… WRITES IT AND ITS ENEMIES." % _index.text


## Exports every planet of the galaxy (and their enemies) plus the style file.
func export_galaxy() -> Array[Dictionary]:
	if busy or OS.has_feature("web"):
		return []
	var count: int = clampi(int(_galaxy_count.text), 1, 60)
	_set_busy(true, "EXPORTING %d PLANETS…" % count)
	var with_enemies := _with_enemies.button_pressed and _enemies_available()
	var generated := enemy_source == &"generated"
	var results := await PixelGenExporter.batch_galaxy(baker, galaxy, _make_asset(""), export_folder,
		count, _name.text, int(_index.text), library if with_enemies and not generated else null,
		with_enemies and generated, enemy_frames, enemy_style)
	var written := results.filter(func(r: Dictionary) -> bool: return not r.files.is_empty()).size()
	_report("SAVED %d PLANETS%s + STYLE FILE." % [written, " WITH ENEMIES" if with_enemies else ""])
	_set_busy(false)
	if written and reveal_exports:
		OS.shell_open(export_folder)
	return results


func _choose_save_style() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save galaxy style", "*.galaxy.tres ; Galaxy style")
	d.current_dir = export_folder
	d.current_file = galaxy.file_name()
	d.file_selected.connect(func(path: String) -> void: save_galaxy_style(path))
	d.popup_centered_ratio(0.6)


func _choose_load_style() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load galaxy style", "*.galaxy.tres ; Galaxy style")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_galaxy_style(path))
	d.popup_centered_ratio(0.6)


func save_galaxy_style(path: String) -> Error:
	if not path.ends_with(".galaxy.tres"):
		path = path.get_basename().trim_suffix(".galaxy") + ".galaxy.tres"
	var err := ResourceSaver.save(galaxy, path)
	_status.text = ("SAVED STYLE %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE STYLE."
	return err


func load_galaxy_style(path: String) -> bool:
	var style := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenGalaxyStyle
	if style == null:
		_status.text = "NOT A GALAXY STYLE."
		return false
	set_galaxy_style(style)
	_status.text = "LOADED STYLE %s" % path.get_file()
	return true


# =============================================================================
# Export sheet, export, batch, presets
# =============================================================================

## Opens the export sheet for the current mode.
func open_export() -> void:
	var galaxy_mode := mode == Mode.GALAXY
	_sheet_title.text = "EXPORT GALAXY (%d PLANETS)" % clampi(int(_galaxy_count.text), 1, 60) if galaxy_mode \
		else "EXPORT %s" % gen.get_display_name().to_upper()
	_batch_row.visible = not galaxy_mode
	_with_enemies.disabled = not _enemies_available()
	_sheet_status.text = "" if _enemies_available() else "No enemy designs: choose a folder in the ALIENS tab to export enemies too."
	_update_folder_labels()
	_sheet.visible = true


func close_export() -> void:
	_sheet.visible = false


func _export_from_sheet() -> void:
	if mode == Mode.GALAXY:
		await export_galaxy()
	elif clampi(int(_count.text), 1, 500) > 1:
		await export_batch()
	else:
		var files := await export_current()
		if not files.is_empty() and _with_enemies.button_pressed and _enemies_available():
			var efiles := export_enemies()
			_report("SAVED %s + PRESET%s" % [files[0].get_file().to_upper(), " + ENEMIES" if efiles.size() >= 4 else ""])


func _update_output_rows() -> void:
	var o := _output.get_selected_id()
	_grid_row.visible = o == Output.GRID_SHEET
	_gif_row.visible = o == Output.GIF
	_arkerion_hint.visible = o == Output.ARKERION_SHEET


func _make_asset(file_name: String) -> PixelGenAsset:
	var asset := PixelGenAsset.new()
	asset.params = params.duplicate(true)
	asset.file_name = file_name
	match _output.get_selected_id():
		Output.ARKERION_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.arkerion_planet()
		Output.GRID_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.grid(max(1, int(_cols.text)), max(1, int(_rows.text)), max(0, int(_margin.text)))
		Output.PNG:
			asset.kind = PixelGenAsset.Kind.PNG
		Output.GIF:
			asset.kind = PixelGenAsset.Kind.GIF
			asset.gif_frames = max(2, int(_gif_frames.text))
			asset.gif_frame_delay = max(0.01, float(_gif_seconds.text)) / asset.gif_frames
	return asset


func _file_name(n: int, random_seed: int) -> String:
	return _name.text.format({"n": n, "seed": random_seed, "type": String(gen.get_id()).get_slice(".", 1)})


## Status for both the sheet and the bottom bar.
func _report(text: String) -> void:
	_status.text = text
	_sheet_status.text = text


## Exports the current planet. Returns the files written.
func export_current() -> PackedStringArray:
	if busy:
		return PackedStringArray()
	var asset := _make_asset(_file_name(int(_index.text), params.random_seed))
	_set_busy(true, "EXPORTING %s…" % asset.output_file())
	var result := await PixelGenExporter.render(baker, asset)
	var files := PackedStringArray()
	if result.has("error"):
		_report("NOT EXPORTED: " + result.error)
	elif result.is_empty():
		_report("CANCELLED.")
	elif OS.has_feature("web"):
		var bytes: PackedByteArray = result.gif if result.has("gif") else result.image.save_png_to_buffer()
		JavaScriptBridge.download_buffer(bytes, asset.output_file(), "image/gif" if result.has("gif") else "image/png")
		_report("DOWNLOADED %s" % asset.output_file())
	else:
		files = PixelGenExporter.save(asset, result, export_folder)
		_report(("SAVED %s + PRESET" % asset.output_file()) if not files.is_empty() else "COULD NOT WRITE TO THE FOLDER.")
	_set_busy(false)
	if not files.is_empty() and reveal_exports:
		OS.shell_show_in_file_manager(files[0])
	return files


## Exports HOW MANY planets from this seed on with the current settings.
func export_batch() -> Array[Dictionary]:
	if busy or OS.has_feature("web"):
		return []
	var count: int = clampi(int(_count.text), 1, 500)
	_set_busy(true, "EXPORTING %d…" % count)
	var results := await PixelGenExporter.batch(baker, [gen.get_id()], _make_asset(""), export_folder,
		params.random_seed, count, _name.text, int(_index.text), palette_from_seed)
	var written := results.filter(func(r: Dictionary) -> bool: return not r.files.is_empty()).size()
	var skipped := 0
	for r in results:
		skipped += r.skipped.size()
	_report("SAVED %d OF %d%s." % [written, count, (", SKIPPED %d BAD SEEDS" % skipped) if skipped else ""])
	if not results.is_empty():
		_index.text = str(int(_index.text) + results.size())
	_set_busy(false)
	if written and reveal_exports:
		OS.shell_open(export_folder)
	return results


func _set_busy(on: bool, message := "") -> void:
	busy = on
	_export_button.disabled = on
	_progress.get_parent().visible = on
	_progress.value = 0
	if on:
		_report(message)


func save_preset(path: String) -> Error:
	if not path.ends_with(PRESET_EXT):
		path = path.get_basename().trim_suffix(".pixelgen") + PRESET_EXT
	var asset := _make_asset(path.get_file().trim_suffix(PRESET_EXT).get_basename())
	var err := ResourceSaver.save(asset, path)
	_status.text = ("SAVED PRESET %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE PRESET."
	return err


func load_preset(path: String) -> bool:
	var asset := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenAsset
	var g := PixelGenRegistry.find(asset.params.generator_id) if asset and asset.params else null
	if g == null:
		_status.text = "NOT A PIXELPLANETS PRESET."
		return false
	_open_params(asset.params.duplicate(true), false)
	match asset.kind:
		PixelGenAsset.Kind.PNG:
			_output.select(_output.get_item_index(Output.PNG))
		PixelGenAsset.Kind.GIF:
			_output.select(_output.get_item_index(Output.GIF))
			_gif_frames.text = str(asset.gif_frames)
			_gif_seconds.text = str(snappedf(asset.gif_frames * asset.gif_frame_delay, 0.01))
		PixelGenAsset.Kind.SHEET:
			if asset.layout.arkerion_compatible:
				_output.select(_output.get_item_index(Output.ARKERION_SHEET))
			else:
				_output.select(_output.get_item_index(Output.GRID_SHEET))
				_cols.text = str(asset.layout.columns)
				_rows.text = str(asset.layout.rows)
				_margin.text = str(asset.layout.margin)
	_update_output_rows()
	if not asset.file_name.is_empty():
		_name.text = asset.file_name
	_rebuild_planet()
	_status.text = "LOADED %s" % path.get_file()
	return true


func _choose_folder() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "Export folder")
	d.current_dir = export_folder
	d.dir_selected.connect(func(dir: String) -> void:
		export_folder = dir
		_update_folder_labels()
		_save_settings())
	d.popup_centered_ratio(0.6)


func _choose_save_preset() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save preset")
	d.current_dir = export_folder
	d.current_file = _file_name(int(_index.text), params.random_seed) + PRESET_EXT
	d.file_selected.connect(func(path: String) -> void: save_preset(path))
	d.popup_centered_ratio(0.6)


func _choose_load_preset() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load preset")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_preset(path))
	d.popup_centered_ratio(0.6)


func _choose_enemy_folder() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "Enemy sprite folder")
	if not enemy_folder.is_empty():
		d.current_dir = enemy_folder
	d.dir_selected.connect(func(dir: String) -> void:
		set_enemy_folder(dir)
		_save_settings())
	d.popup_centered_ratio(0.6)


func _choose_save_roster() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save roster", "*.roster.tres ; Enemy roster")
	d.current_dir = export_folder
	d.current_file = _file_name(int(_index.text), params.random_seed) + ".roster.tres"
	d.file_selected.connect(func(path: String) -> void: save_roster(path))
	d.popup_centered_ratio(0.6)


func _choose_load_roster() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load roster", "*.roster.tres ; Enemy roster")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_roster(path))
	d.popup_centered_ratio(0.6)


func save_roster(path: String) -> Error:
	if not path.ends_with(".roster.tres"):
		path = path.get_basename().trim_suffix(".roster") + ".roster.tres"
	var err := ResourceSaver.save(roster, path)
	_status.text = ("SAVED ROSTER %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE ROSTER."
	return err


func load_roster(path: String) -> bool:
	var r := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenEnemyRoster
	if r == null:
		_status.text = "NOT AN ENEMY ROSTER."
		return false
	set_roster(r)
	_status.text = "LOADED ROSTER %s" % path.get_file()
	return true


func _file_dialog(file_mode: FileDialog.FileMode, title: String, filter := "*.pixelgen.tres ; PixelPlanets preset") -> FileDialog:
	var d := FileDialog.new()
	d.file_mode = file_mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = title
	if file_mode != FileDialog.FILE_MODE_OPEN_DIR:
		d.filters = PackedStringArray([filter])
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free.call_deferred())
	add_child(d)
	return d


func _update_folder_labels() -> void:
	var short := export_folder.replace(OS.get_environment("HOME"), "~")
	_folder_button.text = short.to_upper()
	_folder_button.tooltip_text = "Export folder: %s (click to change)" % export_folder
	_sheet_folder.text = short.to_upper()
	_sheet_folder.tooltip_text = export_folder


# --- settings ---------------------------------------------------------------------

var _settings := ConfigFile.new()


func _load_settings() -> void:
	if _settings.load(settings_path) == OK:
		export_folder = _settings.get_value("export", "folder", export_folder)
		palette_from_seed = _settings.get_value("planet", "palette_from_seed", palette_from_seed)
		enemy_folder = _settings.get_value("enemies", "library", enemy_folder)
		enemy_source = StringName(_settings.get_value("enemies", "source", enemy_source))
		enemy_frames = int(_settings.get_value("enemies", "frames", enemy_frames))
		enemy_style = StringName(_settings.get_value("enemies", "style", enemy_style))


func _setting(key: String, default: Variant) -> Variant:
	return _settings.get_value("export", key, default)


func _save_settings() -> void:
	if _output == null or _name == null:
		return
	_settings.set_value("export", "folder", export_folder)
	_settings.set_value("export", "output", _output.get_selected_id())
	_settings.set_value("export", "name", _name.text)
	_settings.set_value("planet", "palette_from_seed", palette_from_seed)
	_settings.set_value("enemies", "library", enemy_folder)
	_settings.set_value("enemies", "source", String(enemy_source))
	_settings.set_value("enemies", "frames", enemy_frames)
	_settings.set_value("enemies", "style", String(enemy_style))
	_settings.save(settings_path)


# =============================================================================
# Self-test for exported builds:  PixelPlanets -- --selftest
# =============================================================================

func _selftest() -> void:
	var lines := [] # an Array, so the lambda below appends to this same list
	var fails := 0
	var check := func(ok: bool, what: String) -> void:
		lines.append(("ok    " if ok else "FAIL  ") + what)
	var dir := OS.get_user_data_dir().path_join("selftest")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	reveal_exports = false
	var saved_folder := export_folder
	export_folder = dir

	check.call(generators.size() >= 12, "found %d generators in the build" % generators.size())
	var win := DisplayServer.window_get_size()
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	check.call(win.x % BASE_SIZE.x == 0 and win.y % BASE_SIZE.y == 0 and win.x <= screen.x and win.y <= screen.y,
		"window %s is a whole multiple of %s and fits the screen %s" % [win, BASE_SIZE, screen])
	_seed.text = "1234567"
	select_type(0)
	_output.select(_output.get_item_index(Output.ARKERION_SHEET))
	_name.text = "planet_{n}"
	_index.text = "21"
	var files := await export_current()
	var sheet := Image.load_from_file(dir.path_join("planet_21.png"))
	check.call(files.size() == 2 and sheet != null and sheet.get_size() == Vector2i(5000, 300), "Arkerion sheet + preset written: %s" % [Array(files).map(func(f): return f.get_file())])
	_output.select(_output.get_item_index(Output.GIF))
	_gif_frames.text = "6"
	files = await export_current()
	check.call(files.size() == 2 and FileAccess.get_file_as_bytes(files[0]).slice(0, 6).get_string_from_ascii() == "GIF89a", "GIF written")
	check.call(save_preset(dir.path_join("saved" + PRESET_EXT)) == OK and load_preset(dir.path_join("saved" + PRESET_EXT)), "preset saves and loads")
	select_type(generators.find(PixelGenRegistry.find(&"planet.asteroid")))
	_output.select(_output.get_item_index(Output.PNG))
	_seed.text = "5003"
	_on_seed_changed()
	_name.text = "asteroid_{seed}"
	_count.text = "2"
	var results := await export_batch()
	check.call(results.size() == 2 and Array(results[0].skipped) == [5003], "batch skips the tiny asteroid: %s" % [results.map(func(r): return r.seed)])

	check.call(_mode_buttons.size() == 3 and roster != null, "PLANET, GALAXY and ALIENS modes are there")
	var source := enemy_source
	set_enemy_source(&"generated")
	# The part kit is local art: check it only when the build carries it.
	if DirAccess.dir_exists_absolute(AlienKit.DEFAULT_DIR):
		var kit: Dictionary = AlienKit.kit()
		check.call(AlienKit.available() and roster.style == &"kit", "part kit loads in the build: %d parts" % int(kit.count))
	var gfiles := roster.export(null, dir, "aliens_test")
	check.call(gfiles.size() == 5 and Image.load_from_file(dir.path_join("aliens_test_elite_enemy.png")).get_size() == Vector2i(512, 128),
		"generated enemies exported: %s" % [Array(gfiles).map(func(f): return f.get_file())])
	if not ResourceLoader.list_directory(BUILT_IN_ENEMIES).is_empty():
		set_enemy_source(&"library")
		var designs := set_enemy_folder("")
		var efiles := roster.export(recolor_gen, dir, "enemies_test")
		check.call(designs > 0 and efiles.size() == 4, "built-in enemies in the build: %d designs, roster exported" % designs)
	set_enemy_source(source)
	check.call(_galaxy_styles.size() >= 4, "found %d galaxy styles in the build" % _galaxy_styles.size())
	set_galaxy_style(_galaxy_styles[0].duplicate(true))
	_galaxy_count.text = "3"
	_name.text = "galaxy_{n}"
	var planets := await export_galaxy()
	check.call(planets.size() == 3 and FileAccess.file_exists(dir.path_join(galaxy.file_name())), "galaxy export: %s" % [planets.map(func(r): return r.type)])

	export_folder = saved_folder
	for line in lines:
		if line.begins_with("FAIL"):
			fails += 1
	lines.append("app_selftest: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	print("\n".join(PackedStringArray(lines)))
	get_tree().quit(1 if fails else 0)
