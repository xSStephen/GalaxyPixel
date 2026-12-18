@tool
class_name PixelGenRecolor
extends PixelGenerator
## Recolours hand-made sprites (see PixelGenSpriteLibrary): new enemies for a
## planet or galaxy from existing designs, keeping their shapes, shading and
## outlines. Arkerion already does this by hand (Kepler and Ember share designs).
##
## Accent pixels (saturated and bright: glowing cores, engines, trims) all move
## by the same hue shift, so multi-accent designs stay coherent. Metal body pixels
## keep their brightness and can get a light coat of the new hue (body_tint).
## Rendering is done on the CPU, pixel by pixel: exact and the same everywhere.
##
## Params (in PixelGenParams.overrides, also shown as Tuning in the Inspector):
##   source             design id, e.g. "regular/kepler/2"
##   hue_shift          added to every accent hue (0 = keep, 0.5 = opposite colour)
##   accent_saturation  accent saturation scale
##   accent_brightness  accent brightness scale
##   body_tint          0 = metal untouched, 1 = metal fully coloured
##   body_hue_offset    body tint hue relative to the new accent hue
##   accent_unify       0 = accents keep their differences (all move together);
##                      1 = every accent lands on the new hue (for multi-coloured designs)

## A pixel is an accent when it is at least this saturated and bright.
const ACCENT_MIN_SATURATION := 0.35
const ACCENT_MIN_VALUE := 0.25
## Saturation a fully tinted body pixel gets.
const BODY_TINT_SATURATION := 0.35

const TUNING: Array[Dictionary] = [
	{"name": "hue_shift", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-0.5,0.5,0.001", "default": 0.0},
	{"name": "accent_saturation", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,2,0.01", "default": 1.0},
	{"name": "accent_brightness", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,2,0.01", "default": 1.0},
	{"name": "body_tint", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,1,0.01", "default": 0.0},
	{"name": "body_hue_offset", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-0.5,0.5,0.001", "default": 0.0},
	{"name": "accent_unify", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,1,0.01", "default": 0.0},
]

var library: PixelGenSpriteLibrary


func _init(sprite_library: PixelGenSpriteLibrary = null) -> void:
	library = sprite_library


func get_id() -> StringName:
	return &"enemy.recolor"


func get_display_name() -> String:
	return "Enemy (recolour)"


func get_category() -> StringName:
	return &"enemy"


## Picks a design by seed; colours start unchanged.
func make_params(random_seed: int) -> PixelGenParams:
	var p := super.make_params(random_seed)
	p.size_px = 64
	if library and not library.ids.is_empty():
		var i := PixelGenSeedStream.new(random_seed).derive("design").range_i(0, library.ids.size() - 1)
		p.overrides["source"] = library.ids[i]
	return p


## Params that recolour `design` so its accents land on `target_hue` (0..1).
func params_for(design: String, target_hue: float, body_tint := 0.0, random_seed := 0, unify := 0.0) -> PixelGenParams:
	var p := super.make_params(random_seed)
	p.size_px = library.frame_size(design).x
	p.overrides["source"] = design
	var shift := wrapf(fposmod(target_hue, 1.0) - library.accent_hue(design), -0.5, 0.5)
	if not is_zero_approx(shift):
		p.overrides["hue_shift"] = shift
	if body_tint > 0.0:
		p.overrides["body_tint"] = body_tint
	if unify > 0.0:
		p.overrides["accent_unify"] = unify
	return p


func frame_size(p: PixelGenParams) -> Vector2i:
	var src := _source(p)
	return library.frame_size(src) if not src.is_empty() else Vector2i(p.size_px, p.size_px)


func render_image(p: PixelGenParams, _t := 0.0) -> Image:
	var src := _source(p)
	if src.is_empty():
		return Image.create_empty(p.size_px, p.size_px, false, Image.FORMAT_RGBA8)
	return recolor(library.image(src), library.accent_hue(src),
		_value(p, "hue_shift"), _value(p, "accent_saturation"), _value(p, "accent_brightness"),
		_value(p, "body_tint"), _value(p, "body_hue_offset"), _value(p, "accent_unify"))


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


## Reads a design id from params; empty if missing or not in the library.
func _source(p: PixelGenParams) -> String:
	var src: String = p.overrides.get("source", "")
	return src if library and library.has(src) else ""


func _value(p: PixelGenParams, key: String) -> float:
	for d in TUNING:
		if d.name == key:
			return float(p.overrides.get(key, d["default"]))
	return 0.0


## Colour-wheel average hue of an image's accent pixels, weighted by how vivid
## they are. 0 if it has none.
static func accent_hue_of(img: Image) -> float:
	var sum := Vector2.ZERO
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.s >= ACCENT_MIN_SATURATION and c.v >= ACCENT_MIN_VALUE:
				sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * c.s * c.v
	return fposmod(sum.angle() / TAU, 1.0) if sum.length() > 0.0001 else 0.0


## The recolour itself. Pixels that a setting doesn't touch keep their exact
## original value (no colour-space round trip), so neutral settings return an
## identical copy.
static func recolor(src: Image, own_accent_hue: float, hue_shift := 0.0, accent_saturation := 1.0,
		accent_brightness := 1.0, body_tint := 0.0, body_hue_offset := 0.0, accent_unify := 0.0) -> Image:
	var out := src.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var touch_accent := not is_zero_approx(hue_shift) or accent_saturation != 1.0 or accent_brightness != 1.0 or accent_unify > 0.0
	var touch_body := body_tint > 0.0
	if not touch_accent and not touch_body:
		return out
	var body_hue := fposmod(own_accent_hue + hue_shift + body_hue_offset, 1.0)
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			if c.s >= ACCENT_MIN_SATURATION and c.v >= ACCENT_MIN_VALUE:
				if touch_accent:
					var h := c.h + hue_shift
					if accent_unify > 0.0:
						# Pull each accent towards the new hue by `accent_unify` of its distance.
						h = own_accent_hue + hue_shift + wrapf(c.h - own_accent_hue, -0.5, 0.5) * (1.0 - accent_unify)
					out.set_pixel(x, y, Color.from_hsv(fposmod(h, 1.0),
						clampf(c.s * accent_saturation, 0.0, 1.0), clampf(c.v * accent_brightness, 0.0, 1.0), c.a))
			elif touch_body:
				out.set_pixel(x, y, Color.from_hsv(body_hue,
					clampf(c.s * (1.0 - body_tint) + body_tint * BODY_TINT_SATURATION, 0.0, 1.0), c.v, c.a))
	return out
