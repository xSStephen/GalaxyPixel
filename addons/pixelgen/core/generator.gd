@tool
class_name PixelGenerator
extends RefCounted
## Base class for every generator.
##
## A generator holds no per-asset state: what to make lives in PixelGenParams,
## and the live preview/animation lives in the node it creates. Front ends (the
## app, the editor dock, tests) only talk to generators through these methods.


func get_id() -> StringName:
	return &""


func get_display_name() -> String:
	return ""


## Broad kind, e.g. &"planet". Used to group generators in pickers.
func get_category() -> StringName:
	return &""


## Finer grouping inside a category, e.g. &"giants" (see PixelGenRegistry.PLANET_GROUPS).
func get_group() -> StringName:
	return &""


func make_params(random_seed: int) -> PixelGenParams:
	var p := PixelGenParams.new()
	p.generator_id = get_id()
	p.random_seed = random_seed
	p.format_version = PixelGenParams.CURRENT_FORMAT
	return p


## Size of one rendered frame. Can be bigger than size_px (rings, flares).
func frame_size(p: PixelGenParams) -> Vector2i:
	return Vector2i(p.size_px, p.size_px)


## Where the node's origin goes inside the frame.
func frame_origin(_p: PixelGenParams) -> Vector2:
	return Vector2.ZERO


## For generators that draw on the CPU: the finished frame at loop time `t`.
## Returns null for generators that render with shaders (PixelGenFrameBaker then
## renders them off-screen). Images returned here are used as they are.
func render_image(_p: PixelGenParams, _t := 0.0) -> Image:
	return null


## Builds a live node for `p`. It animates on its own until set_loop_time() is called.
func create_node(_p: PixelGenParams) -> Node2D:
	return null


## Pushes `p` into a node made by create_node(). Cheap enough to call on every slider move.
func apply(_node: Node2D, _p: PixelGenParams) -> void:
	pass


## Freezes the node at loop position t in [0, 1). t = 0 and t = 1 look the same.
func set_loop_time(_node: Node2D, _t: float) -> void:
	pass


## Lets the node animate in real time again after set_loop_time().
func set_live(_node: Node2D, _live: bool) -> void:
	pass


func default_colors() -> PackedColorArray:
	return PackedColorArray()


## A random palette (same length as default_colors()). Pass a stream to make it
## reproducible, e.g. PixelGenSeedStream.new(p.random_seed).derive("palette");
## without one it is different every time.
func random_colors(_rng: PixelGenSeedStream = null) -> PackedColorArray:
	return default_colors()


## Tunable values ("Layer/uniform") this generator already varies per seed,
## e.g. "Cloud/cloud_cover". Galaxy styles may narrow their ranges.
func seeded_values() -> PackedStringArray:
	return PackedStringArray()


## True if accepts() actually looks at the frame (so callers can skip rendering one).
func checks_frames() -> bool:
	return false


## Whether a rendered first frame is good enough to keep. Batch generation
## skips seeds that fail this (e.g. asteroids that came out too small).
func accepts(_frame: Image) -> bool:
	return true


## Preview zoom hint for the standalone app (1, 2 or 2.5).
func preview_zoom() -> float:
	return 1.0


func layer_names() -> PackedStringArray:
	return PackedStringArray()


## Tunable values beyond the common ones in PixelGenParams, as property-list
## dictionaries (name, type, hint, hint_string, default). Names are the keys
## used in PixelGenParams.overrides.
func describe_params() -> Array[Dictionary]:
	return []
