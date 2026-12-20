@tool
class_name PixelGenAlien
extends PixelGenerator
## Procedural enemies: new shapes from a seed, painted in Arkerion's style
## (see alien_plans.gd and alien_painter.gd). Unlike PixelGenRecolor it needs
## no source art. Rendering is on the CPU and pixel-exact.
## random_seed is the roster seed: the five roles of one seed share a faction
## look (see PixelGenAlienPlans.faction()).
##
## Params (in PixelGenParams.overrides, also shown as Tuning in the Inspector):
##   role         grunt, spreader, tank, threat, spice (64 px), elite_0..elite_3
##                or mini_boss (drawn at twice size_px)
##   accent_hue   hue of glows, traces and trims (0..1)

const Plans := preload("res://addons/pixelgen/enemies/alien_plans.gd")
const ROLES: Array[StringName] = [&"grunt", &"spreader", &"tank", &"threat", &"spice",
	&"elite_0", &"elite_1", &"elite_2", &"elite_3", &"mini_boss"]

const TUNING: Array[Dictionary] = [
	{"name": "accent_hue", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,1,0.001", "default": 0.52},
]


func get_id() -> StringName:
	return &"enemy.procedural"


func get_display_name() -> String:
	return "Enemy (procedural)"


func get_category() -> StringName:
	return &"enemy"


func make_params(random_seed: int) -> PixelGenParams:
	var p := super.make_params(random_seed)
	p.size_px = 64
	p.overrides["role"] = &"grunt"
	return p


func render_image(p: PixelGenParams, _t := 0.0) -> Image:
	var role: StringName = StringName(p.overrides.get("role", &"grunt"))
	if not ROLES.has(role):
		role = &"grunt"
	return Plans.render(role, p.random_seed, _hue(p), p.size_px)


func frame_size(p: PixelGenParams) -> Vector2i:
	var role := String(p.overrides.get("role", ""))
	var big := role.begins_with("elite") or role == "mini_boss"
	return Vector2i(p.size_px, p.size_px) * (2 if big else 1)


## Arkerion's "<name>_regular_enemy.png" for these params' seed and accent:
## the five regular roles side by side, 5 x size_px wide (320 x 64 at 64 px).
## frames = 2 adds the firing pose as a second row (320 x 128).
func regular_sheet(p: PixelGenParams, frames := 1) -> Image:
	return Plans.regular_sheet(p.random_seed, _hue(p), p.size_px, frames)


## Arkerion's "<name>_elite_enemy.png": four 128 px elites side by side (512 x 128).
func elite_sheet(p: PixelGenParams) -> Image:
	return Plans.elite_sheet(p.random_seed, _hue(p), p.size_px)


## The 128 px mini-boss.
func mini_boss(p: PixelGenParams) -> Image:
	return Plans.render(&"mini_boss", p.random_seed, _hue(p), p.size_px)


## The mini-boss hitbox the way Arkerion's mini_boss.gd stores it: the opaque
## pixel bounds inside the 128 px frame.
static func hitbox(img: Image) -> Rect2i:
	return img.get_used_rect()


func _hue(p: PixelGenParams) -> float:
	return float(p.overrides.get("accent_hue", TUNING[0]["default"]))


func create_node(p: PixelGenParams) -> Node2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	apply(sprite, p)
	return sprite


func apply(node: Node2D, p: PixelGenParams) -> void:
	(node as Sprite2D).texture = ImageTexture.create_from_image(render_image(p))


func describe_params() -> Array[Dictionary]:
	return TUNING
