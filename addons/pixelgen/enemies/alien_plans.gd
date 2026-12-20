@tool
class_name PixelGenAlienPlans
extends RefCounted
## Body plans for procedural enemies: they decide which parts go where, then
## PixelGenAlienPainter paints them. Every random choice comes from its own
## named PixelGenSeedStream key, so a design is fixed by its seed.
## Enemies face down (nose at the bottom, engines at the top), mirrored left-right.
##
## One seed makes a whole roster (a faction): the faction stream fixes what the
## five roles share (metal, second accent, preferred hull, body, wings and core,
## how faceted, how many circuits); each role's own stream fixes its shape.
## Roles follow Arkerion's PLANET_ROSTERS columns:
##   grunt     fodder: one hull, one pair of wings, fills most of the frame
##   spreader  wide and short, emitters along the wings (spread shots)
##   tank      bulky armoured mass, stub wings, big core
##   threat    tall and aggressive: pointed nose, long prongs, cannons
##   spice     the odd one: tentacles, crystals or a ring, second accent colour

const Painter := preload("res://addons/pixelgen/enemies/alien_painter.gd")

const ROLES: Array[StringName] = [&"grunt", &"spreader", &"tank", &"threat", &"spice"]

## Hull outlines as half-width profiles, top (back) to bottom (nose).
const HULLS := {
	"bullet": [0.55, 0.9, 1.0, 0.95, 0.7, 0.3],
	"teardrop": [0.6, 1.0, 0.95, 0.75, 0.45, 0.15],
	"diamond": [0.3, 0.75, 1.0, 0.7, 0.35, 0.1],
	"beetle": [0.5, 0.95, 1.0, 1.0, 0.85, 0.45],
	"wasp": [0.7, 1.0, 0.6, 0.8, 0.6, 0.2],
	"arrow": [0.45, 0.6, 0.75, 1.0, 0.6, 0.1],
	"block": [0.75, 1.0, 1.0, 1.0, 0.9, 0.6],
}
const WINGS := ["swept", "delta", "forward", "stub", "crescent", "split"]
const ENGINES := ["tips", "flanks", "rear"]
const CORES := ["canopy", "core", "eye"]
## Broad armour plates under the hull, as polygons in units of the body
## half-width (x) and hull length (y, 0 = back, 1 = nose). Left half; mirrored.
const BODIES := {
	"arrowhead": [[0.0, 1.08], [-0.55, 0.78], [-1.0, 0.42], [-0.8, 0.12], [-0.3, 0.02], [0.0, 0.1]],
	"hex": [[0.0, 0.98], [-0.6, 0.85], [-1.0, 0.55], [-1.0, 0.3], [-0.6, 0.05], [0.0, 0.05]],
	"shield": [[0.0, 1.02], [-0.45, 0.9], [-0.9, 0.62], [-1.0, 0.25], [-0.75, 0.08], [0.0, 0.16]],
	"manta": [[0.0, 0.95], [-0.35, 0.82], [-1.0, 0.55], [-0.95, 0.4], [-0.4, 0.3], [-0.35, 0.05], [0.0, 0.08]],
}

## What each role allows. Ranges are [min, max] in 64 px units; odds are 0..1.
const ROLE_PLANS := {
	&"grunt": {
		"hull_len": [34.0, 46.0], "hull_w": [7.0, 10.5], "hulls": ["bullet", "teardrop", "diamond", "beetle", "wasp", "arrow"],
		"body": 0.55, "body_w": [1.6, 2.4], "bodies": ["arrowhead", "hex", "shield", "manta"],
		"wings": WINGS, "wing_t": [0.3, 0.55], "root": [12.0, 18.0], "span": [11.0, 19.0], "sweep": [3.0, 11.0],
		"engines": ENGINES, "cores": CORES, "prongs": 0.45, "prong_len": [5.0, 9.0], "armour": 0.5,
		"spikes": 0.4, "extras": [],
	},
	&"spreader": {
		"hull_len": [26.0, 34.0], "hull_w": [7.0, 9.5], "hulls": ["bullet", "beetle", "block", "teardrop"],
		"body": 0.7, "body_w": [2.2, 3.0], "bodies": ["manta", "hex", "shield"],
		"wings": ["swept", "stub", "crescent", "split", "forward"], "wing_t": [0.4, 0.65], "root": [12.0, 16.0],
		"span": [16.0, 22.0], "sweep": [-2.0, 5.0],
		"engines": ["flanks", "rear"], "cores": CORES, "prongs": 0.15, "prong_len": [4.0, 6.0], "armour": 0.4,
		"spikes": 0.2, "extras": ["emitters"],
	},
	&"tank": {
		"hull_len": [40.0, 50.0], "hull_w": [11.0, 14.0], "hulls": ["beetle", "block", "bullet"],
		"body": 1.0, "body_w": [1.9, 2.3], "bodies": ["hex", "shield"],
		"wings": ["stub"], "wing_t": [0.35, 0.55], "root": [14.0, 20.0], "span": [6.0, 10.0], "sweep": [0.0, 4.0],
		"engines": ["flanks", "rear"], "cores": ["core", "core", "eye"], "prongs": 0.15, "prong_len": [4.0, 6.0],
		"armour": 1.0, "spikes": 0.1, "extras": ["plating"], "facets": 0.7,
	},
	&"threat": {
		"hull_len": [44.0, 54.0], "hull_w": [7.0, 9.5], "hulls": ["diamond", "arrow", "teardrop", "wasp"],
		"body": 0.35, "body_w": [1.6, 2.1], "bodies": ["arrowhead", "manta"],
		"wings": ["swept", "forward", "delta", "split"], "wing_t": [0.25, 0.45], "root": [12.0, 18.0],
		"span": [12.0, 18.0], "sweep": [4.0, 12.0],
		"engines": ENGINES, "cores": ["core", "eye"], "prongs": 1.0, "prong_len": [8.0, 13.0], "armour": 0.5,
		"spikes": 0.7, "extras": ["cannons"],
	},
	&"spice": {
		"hull_len": [30.0, 40.0], "hull_w": [8.0, 11.0], "hulls": ["beetle", "bullet", "teardrop", "wasp"],
		"body": 0.3, "body_w": [1.6, 2.2], "bodies": ["shield", "hex", "manta"],
		"wings": ["stub", "crescent", "swept", "delta"], "wing_t": [0.3, 0.5], "root": [10.0, 14.0],
		"span": [7.0, 13.0], "sweep": [2.0, 8.0],
		"engines": ["flanks", "rear"], "cores": CORES, "prongs": 0.2, "prong_len": [4.0, 7.0], "armour": 0.3,
		"spikes": 0.2, "extras": ["tentacles", "crystals", "ring"], "accent2": true,
	},
}


const ELITE_ROLES: Array[StringName] = [&"elite_0", &"elite_1", &"elite_2", &"elite_3"]
## Elites: a regular role grown to 128 px with more parts at once.
const ELITE_PLANS := {
	&"elite_0": {"base": &"grunt", "changes": {"extras": ["cannons"], "extras_all": true, "armour": 0.8,
		"wings": ["split", "swept", "crescent"], "body": 0.8, "spikes": 0.6}},
	&"elite_1": {"base": &"tank", "changes": {"extras": ["plating", "emitters"], "extras_all": true}},
	&"elite_2": {"base": &"threat", "changes": {"extras": ["cannons"], "extras_all": true, "wings": ["split", "forward", "swept"]}},
	&"elite_3": {"base": &"spice", "changes": {"extras": ["tentacles", "crystals"], "extras_all": true, "body": 0.6,
		"hull_len": [36.0, 46.0], "hull_w": [10.0, 13.0], "span": [10.0, 16.0], "root": [12.0, 17.0]}},
}
## Mini-boss carrier: a big armoured ship with every weapon.
const CARRIER_PLAN := {
	"hull_len": [44.0, 54.0], "hull_w": [10.0, 13.0], "hulls": ["bullet", "beetle", "block", "arrow"],
	"body": 1.0, "body_w": [2.2, 2.8], "bodies": ["hex", "shield", "manta", "arrowhead"],
	"wings": ["swept", "split", "stub", "crescent"], "wing_t": [0.3, 0.5], "root": [14.0, 20.0],
	"span": [10.0, 16.0], "sweep": [2.0, 8.0], "engines": ["flanks", "rear", "tips"], "cores": ["core", "eye"],
	"prongs": 0.6, "prong_len": [6.0, 10.0], "armour": 1.0, "spikes": 0.5,
	"extras": ["emitters", "cannons", "plating"], "extras_all": true, "facets": 0.6,
}
const MINI_BOSSES := ["saucer", "orb", "creature", "carrier"]

## Planet-group families (PixelGenRegistry.PLANET_GROUPS): what a faction from
## a planet of that group prefers. Lists replace the faction's own picks;
## ranges replace facets / circuits; metal_lean 0 = cool grey, 1 = towards the
## accent, 2 = muted warm; spice / mini = preferred spice extra and mini-boss.
const FAMILIES := {
	&"worlds": {},
	&"artificial": {"hulls": ["block", "arrow", "bullet"], "bodies": ["hex", "arrowhead"], "wings": ["stub", "swept", "split"],
		"cores": ["canopy", "core"], "facets": [0.6, 0.95], "circuits": [0.6, 1.0], "metal_lean": 0, "spice": "ring", "mini": "carrier"},
	&"barren": {"hulls": ["block", "beetle", "diamond"], "bodies": ["shield", "hex"], "wings": ["stub", "delta"],
		"cores": ["eye", "core"], "facets": [0.5, 0.9], "circuits": [0.0, 0.4], "metal_lean": 2, "spice": "crystals", "mini": "orb"},
	&"small_bodies": {"hulls": ["diamond", "beetle", "arrow"], "bodies": ["shield", "arrowhead"], "wings": ["delta", "forward", "stub"],
		"cores": ["eye"], "facets": [0.6, 0.95], "circuits": [0.0, 0.5], "metal_lean": 2, "spice": "crystals", "mini": "orb"},
	&"giants": {"hulls": ["beetle", "teardrop", "wasp"], "bodies": ["manta", "shield"], "wings": ["crescent", "swept"],
		"cores": ["eye", "canopy"], "facets": [0.0, 0.2], "circuits": [0.1, 0.5], "metal_lean": 1, "spice": "tentacles", "mini": "creature"},
	&"stars": {"hulls": ["arrow", "teardrop", "diamond"], "bodies": ["arrowhead", "manta"], "wings": ["swept", "crescent", "delta"],
		"cores": ["core"], "facets": [0.2, 0.6], "circuits": [0.6, 1.0], "metal_lean": 0, "spice": "ring", "mini": "saucer"},
	&"phenomena": {"hulls": ["wasp", "teardrop", "diamond"], "bodies": ["manta", "hex"], "wings": ["crescent", "split", "forward"],
		"cores": ["eye"], "facets": [0.3, 0.7], "circuits": [0.4, 0.9], "metal_lean": 1, "spice": "crystals", "mini": "saucer", "has2": true},
}


## A finished sprite from the roster seed `random_seed`. `role` is one of ROLES,
## &"elite_0".."elite_3" or &"mini_boss"; `canvas` is the regular size (64),
## elites and mini-bosses are drawn at twice that. frame 1 is the firing pose.
## `opts`: "family" (a planet group, see FAMILIES), "galaxy" (a galaxy seed:
## every roster with the same one shares metal, accents and trim) and
## "mini_kind" (forces the mini-boss kind) and "variants" (role -> shape seed:
## that slot's shape comes from its own seed while the roster's look stays),
## "style" (&"kit": assembled from the part kit, see PixelGenAlienKit; falls
## back to painting when there is no kit) and "kit_dir" (the kit's folder).
static func render(role: StringName, random_seed: int, accent_hue: float, canvas := 64, frame := 0, opts := {}) -> Image:
	if StringName(opts.get("style", &"")) == &"kit":
		# Assembled from the drawn part kit (PixelGenAlienKit), when there is one.
		var kit_img: Image = (load("res://addons/pixelgen/enemies/alien_kit.gd") as GDScript).call(
			"render", role, random_seed, accent_hue, canvas, frame, opts)
		if kit_img != null:
			return kit_img
	var fac := faction(random_seed, opts)
	var p: Painter
	var base := role
	var shape_seed := int((opts.get("variants", {}) as Dictionary).get(String(role), random_seed))
	if role == &"mini_boss":
		p = mini_boss(PixelGenSeedStream.new(shape_seed, "alien/mini_boss"), fac, canvas * 2)
		base = &"spice" if fac.has2 else &"grunt"
	elif ELITE_PLANS.has(role):
		var e: Dictionary = ELITE_PLANS[role]
		base = e.base
		p = ship(base, elite_plan(role), PixelGenSeedStream.new(shape_seed, "alien/" + role), fac, canvas * 2, 1)
	else:
		if not ROLE_PLANS.has(role):
			base = &"grunt"
		p = ship(base, ROLE_PLANS[base], PixelGenSeedStream.new(shape_seed, "alien/" + base), fac, canvas)
	if frame == 1:
		p.add_flashes()
		p.symmetrize()
	return p.render(palette_for(fac, base, accent_hue, role != base or role == &"mini_boss"), 0.25 if frame == 1 else 0.0)


## Arkerion's regular-enemy sheet: the five roles side by side (5 x canvas
## wide). frames = 2 adds the firing pose as a second row (set the planet's
## "anim_rows" to 2 in Arkerion's planet_data.gd to use it).
static func regular_sheet(random_seed: int, accent_hue: float, canvas := 64, frames := 1, opts := {}) -> Image:
	var sheet := Image.create_empty(canvas * ROLES.size(), canvas * frames, false, Image.FORMAT_RGBA8)
	for f in frames:
		for i in ROLES.size():
			var img := render(ROLES[i], random_seed, accent_hue, canvas, f, opts)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * canvas, f * canvas))
	return sheet


## Arkerion's elite sheet: four designs of 2 x canvas side by side (512 x 128).
static func elite_sheet(random_seed: int, accent_hue: float, canvas := 64, opts := {}) -> Image:
	var size := canvas * 2
	var sheet := Image.create_empty(size * ELITE_ROLES.size(), size, false, Image.FORMAT_RGBA8)
	for i in ELITE_ROLES.size():
		var img := render(ELITE_ROLES[i], random_seed, accent_hue, canvas, 0, opts)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * size, 0))
	return sheet


## The plan for an elite: its base role's plan with the elite's changes.
static func elite_plan(role: StringName) -> Dictionary:
	var e: Dictionary = ELITE_PLANS[role]
	var plan: Dictionary = (ROLE_PLANS[e.base] as Dictionary).duplicate()
	plan.merge(e.changes, true)
	return plan


## What the five roles of one roster share. With opts.galaxy the colours,
## trim, facets and circuits come from the galaxy seed instead (shared by every
## planet of the galaxy); with opts.family the planet group's preferences apply.
static func faction(random_seed: int, opts := {}) -> Dictionary:
	var s := PixelGenSeedStream.new(random_seed, "alien/faction")
	var shared := s if not opts.has("galaxy") else PixelGenSeedStream.new(int(opts.galaxy), "alien/galaxy")
	var ms := shared.derive("metal")
	var a := shared.derive("accent2")
	var offsets := [0.5, 0.33, -0.33, 0.17, -0.17]
	var f := {
		"metal_hue": ms.range_f(0.55, 0.68),
		"metal_lean": ms.range_i(0, 3),
		"metal_sat": ms.range_f(0.06, 0.2),
		"metal_offset": ms.range_f(-0.06, 0.06),
		"warm_hue": ms.range_f(0.05, 0.14),
		# Second accent: a hue offset from the accent, used by every role when
		# has2, and by the spice role always.
		"accent2": offsets[a.range_i(0, offsets.size() - 1)],
		"has2": a.next_float() < 0.5,
		"facets": shared.derive("facets").range_f(0.0, 0.8),
		"circuits": shared.derive("circuits").range_f(0.0, 1.0),
		"body": _pick(s.derive("body"), BODIES.keys()),
		"wings": [_pick(s.derive("wing_a"), WINGS), _pick(s.derive("wing_b"), WINGS)],
		"core": _pick(s.derive("core"), CORES),
		"hull": _pick(s.derive("hull"), HULLS.keys()),
		"trim": shared.derive("trim").range_i(0, 2),
		"lights2": shared.derive("lights2").next_float() < 0.7,
		"elite_tint": shared.derive("elite_tint").next_float() < 0.5,
	}
	var fam: Dictionary = FAMILIES.get(StringName(opts.get("family", &"")), {})
	if not fam.is_empty():
		var fs := PixelGenSeedStream.new(random_seed, "alien/family")
		f.hull = _pick(fs.derive("hull"), fam.hulls)
		f.body = _pick(fs.derive("body"), fam.bodies)
		f.wings = [_pick(fs.derive("wing_a"), fam.wings), _pick(fs.derive("wing_b"), fam.wings)]
		f.core = _pick(fs.derive("core"), fam.cores)
		f.facets = fs.derive("facets").range_f(fam.facets[0], fam.facets[1])
		f.circuits = fs.derive("circuits").range_f(fam.circuits[0], fam.circuits[1])
		f.metal_lean = fam.metal_lean
		f.spice = fam.spice
		f.mini = fam.mini
		if fam.has("has2"):
			f.has2 = fam.has2
	if opts.has("mini_kind"):
		f.mini_force = opts.mini_kind
	return f


## The mini-boss kind a roster gets (see MINI_BOSSES), without drawing it.
static func mini_kind(random_seed: int, opts := {}) -> String:
	var fac := faction(random_seed, opts)
	var shape_seed := int((opts.get("variants", {}) as Dictionary).get("mini_boss", random_seed))
	return _mini_kind(PixelGenSeedStream.new(shape_seed, "alien/mini_boss"), fac)


## Shape seeds to offer for one slot: candidate 0 is the slot's current shape,
## the rest come from (roster seed, role, page), so the same page always offers
## the same choices.
static func variant_seeds(random_seed: int, role: StringName, current: int, page := 0, count := 8) -> PackedInt64Array:
	var out := PackedInt64Array([current])
	var s := PixelGenSeedStream.new(random_seed, "variants/%s/%d" % [role, page])
	for k in count - 1:
		out.append(s.derive(str(k)).next_u32())
	return out


static func _mini_kind(s: PixelGenSeedStream, fac: Dictionary) -> String:
	if fac.has("mini_force"):
		return fac.mini_force
	return _prefer(s.derive("kind"), fac.mini, MINI_BOSSES) if fac.has("mini") else _pick(s.derive("kind"), MINI_BOSSES)


## Colour ramps for one role of a faction. Metal is cool grey by default,
## sometimes leaning towards the accent or a muted warm tone.
## `big`: elites and mini-bosses get a longer metal ramp and, for half the
## factions, armour tinted in the accent (or second accent) colour.
static func palette_for(fac: Dictionary, role: StringName, accent_hue: float, big := false) -> Dictionary:
	var hue: float = fac.metal_hue
	match int(fac.metal_lean):
		1:
			hue = fposmod(accent_hue + fac.metal_offset, 1.0)
		2:
			hue = fac.warm_hue
	var sat: float = fac.metal_sat
	if hue < 0.2 or hue > 0.9:
		sat = minf(sat, 0.13)
	var plan: Dictionary = ROLE_PLANS[role]
	var two: bool = fac.has2 or plan.get("accent2", false) or big
	var a2 := fposmod(accent_hue + fac.accent2, 1.0)
	if big and fac.elite_tint:
		hue = a2 if two and fac.has2 else accent_hue
		sat = 0.3
	return Painter.palette(accent_hue, hue, sat, a2 if two else -1.0, 12 if big else 9)


static func _pick(s: PixelGenSeedStream, options: Array) -> Variant:
	return options[s.range_i(0, options.size() - 1)]


## The faction's preference when the role allows it (70% of the time), else
## the role's own pick.
static func _prefer(s: PixelGenSeedStream, preferred: Variant, allowed: Array) -> Variant:
	if allowed.has(preferred) and s.next_float() < 0.7:
		return preferred
	return _pick(s, allowed)


static func _range(s: PixelGenSeedStream, r: Array, k: float) -> float:
	return s.range_f(r[0], r[1]) * k


static func _scaled(profile: Array, w: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v in profile:
		out.append(v * w)
	return out


## Shrinks a polygon towards its centre (for panels inside panels).
static func _inset(pts: PackedVector2Array, f: float) -> PackedVector2Array:
	var centre := Vector2.ZERO
	for q in pts:
		centre += q
	centre /= pts.size()
	var out := PackedVector2Array()
	for q in pts:
		out.append(centre + (q - centre) * f)
	return out


static func _mirror(pts: PackedVector2Array, canvas: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(Vector2(canvas - q.x, q.y))
	return out


## Engraves the edges of a polygon (a panel outline) on part `id`.
static func _panel_lines(p: Painter, id: int, pts: PackedVector2Array) -> void:
	for k in pts.size():
		p.line(id, pts[k], pts[(k + 1) % pts.size()], &"groove")


## A circuit path on the left half: starts at `start`, then 2-3 straight runs
## at 0/45/90 degrees, heading outwards or along the hull. Pixel coordinates.
static func _circuit_path(s: PixelGenSeedStream, start: Vector2, cx: float, k: float) -> Array:
	var dirs := [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(0, -1), Vector2i(0, 1)]
	var at := Vector2i(floori(start.x), floori(start.y))
	var path := [at]
	var last := Vector2i.ZERO
	for _seg in s.range_i(2, 3):
		var d: Vector2i = _pick(s, dirs)
		if d == -last or d == last:
			d = Vector2i(-1, 0) if last != Vector2i(-1, 0) else Vector2i(0, 1)
		var n := roundi(s.range_f(3.0, 7.0) * k)
		at += d * n
		at.x = mini(at.x, floori(cx) - 2)
		path.append(at)
		last = d
	return path


## Builds one enemy of `role` (see ROLE_PLANS) for faction `fac`.
## Layers, bottom to top: wings, low role extras, engines, armour body, hull,
## prongs and shoulder armour, circuits, the core.
## `role` is the base role (it decides tank-only details); `detail` adds
## circuits and panel lines (elites, mini-bosses).
static func ship(role: StringName, plan: Dictionary, s: PixelGenSeedStream, fac: Dictionary, canvas := 64,
		detail := 0) -> Painter:
	var p := Painter.new(canvas)
	var k := canvas / 64.0
	var cx := canvas * 0.5
	var hull_name: String = _prefer(s.derive("hull/shape"), fac.hull, plan.hulls)
	var hull_len := _range(s.derive("hull/length"), plan.hull_len, k)
	var hull_w := _range(s.derive("hull/width"), plan.hull_w, k)
	var y0 := cx - hull_len * 0.5 + s.derive("hull/offset").range_f(-2.0, 2.0) * k
	var y1 := y0 + hull_len
	var has_body: bool = s.derive("body").next_float() < float(plan.body)
	var body_name: String = _prefer(s.derive("body/shape"), fac.body, plan.bodies)
	var body_w := minf(hull_w * _range(s.derive("body/width"), plan.body_w, 1.0), cx - 4.0 * k)
	if has_body and role != &"tank":
		hull_w *= 0.75
	var prof := _scaled(HULLS[hull_name], hull_w)
	var circuit_parts := {}
	var extras: Array = []
	if plan.get("extras_all", false):
		extras = plan.extras
	elif not plan.extras.is_empty():
		extras = [_prefer(s.derive("extra"), fac.spice, plan.extras) if fac.has("spice") else _pick(s.derive("extra"), plan.extras)]
	var lights2: bool = fac.lights2 or plan.get("accent2", false)

	# Wings, under everything else.
	var wing: String = _prefer(s.derive("wing/type"), _pick(s.derive("wing/pref"), fac.wings), plan.wings)
	var ws := s.derive("wing/shape")
	var wy := lerpf(y0, y1, _range(ws, plan.wing_t, 1.0))
	var root := _range(ws, plan.root, k)
	var span := minf(_range(ws, plan.span, k), cx - 3.0 * k - hull_w)
	var sweep := _range(ws, plan.sweep, k)
	var tip_chord := ws.range_f(3.0, 6.0) * k
	match wing:
		"forward":
			sweep = -absf(sweep) * 0.7
		"stub":
			if role != &"tank":
				span *= 0.6
			tip_chord = root * 0.7
			sweep *= 0.3
		"delta":
			tip_chord = 2.0 * k
			wy += root * 0.15
	var tips := []
	var wing_ids := []
	var leads := []
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var rx: float = cx + sx * hull_w * 0.5
		var tx: float = cx + sx * (hull_w + span)
		var ty := wy - sweep
		var pts := PackedVector2Array()
		pts.append(Vector2(rx, wy - root * 0.5))
		if wing == "crescent":
			pts.append(Vector2(lerpf(rx, tx, 0.6), wy - root * 0.5 - sweep * 1.3))
		pts.append(Vector2(tx, ty - tip_chord * 0.5))
		pts.append(Vector2(tx, ty + tip_chord * 0.5))
		if wing == "crescent":
			pts.append(Vector2(lerpf(rx, tx, 0.55), wy + root * 0.1 - sweep * 0.6))
		pts.append(Vector2(rx, wy + root * 0.5))
		var id := p.plate(pts, 0.3, 2.5 * k, Painter.METAL, Vector2(sx * 0.12, 0.05))
		wing_ids.append(id)
		circuit_parts[id] = true
		tips.append(Vector2(tx, ty))
		leads.append([Vector2(rx, wy + root * 0.5), Vector2(tx, ty + tip_chord * 0.5)])
		if wing == "split":
			# A second, smaller wing pair behind the first.
			var by := wy - root * 0.8
			var bx: float = cx + sx * (hull_w + span * 0.6)
			p.plate(PackedVector2Array([Vector2(rx, by - root * 0.35), Vector2(bx, by - sweep - 4.0 * k),
				Vector2(bx, by - sweep - 1.0 * k), Vector2(rx, by + root * 0.25)]), 0.2, 2.0 * k,
				Painter.METAL, Vector2(sx * 0.12, 0.05))
		# A raised armour panel on the wing, with its own panel line.
		if s.derive("wing/panel").next_float() < 0.65:
			var pid := p.plate(_inset(pts, 0.62), 0.55, 1.6 * k, Painter.METAL, Vector2(sx * 0.05, -0.05))
			circuit_parts[pid] = true
			_panel_lines(p, id, _inset(pts, 0.8))
		else:
			_panel_lines(p, id, _inset(pts, 0.7))
		var cross := lerpf(rx, tx, 0.55)
		p.line(id, Vector2(cross, wy - root * 0.5), Vector2(cross, wy + root * 0.5), &"groove")
		if detail > 0:
			_panel_lines(p, id, _inset(pts, 0.45))
			var cross2 := lerpf(rx, tx, 0.3)
			p.line(id, Vector2(cross2, wy - root * 0.5), Vector2(cross2, wy + root * 0.5), &"groove")
		if side == 0:
			var studs := []
			for t in [0.3, 0.5, 0.7]:
				studs.append(Vector2(lerpf(rx, tx, t), lerpf(wy, ty, t) + root * 0.3))
			p.studs(id, studs)

	# Spikes off the wing tips, pointing forward.
	if s.derive("wing/spikes").next_float() < float(plan.spikes):
		var sl := s.derive("wing/spike_len").range_f(4.0, 8.0) * k
		for side in 2:
			var tip: Vector2 = tips[side]
			var sxs := -1.0 if side == 0 else 1.0
			p.strut(tip + Vector2(-sxs * 1.0 * k, 0), tip + Vector2(sxs * 0.5 * k, tip_chord * 0.5 + sl), 2.0 * k, 0.4)

	# Accent trim along the leading edge, and lights near the tips.
	var trim := int(fac.trim) if s.derive("trim").next_float() < 0.7 else s.derive("trim/own").range_i(0, 2)
	for side in 2:
		var lead: Array = leads[side]
		var tip: Vector2 = tips[side]
		if trim == 0:
			p.paint_edge(wing_ids[side], lead[0], lead[1], 1.1 * k, Painter.ACCENT)
		if trim != 2:
			var lp := Vector2(lerpf((lead[0] as Vector2).x, tip.x, 0.8), lerpf(wy, tip.y, 0.8) + 1.0 * k)
			p.ellipse(lp.x, lp.y, 1.6 * k, 1.6 * k, 0.6, 0.3, Painter.GLOW2 if lights2 else Painter.GLOW)

	# Spreader: emitters along the leading edges, firing forward (down).
	if extras.has("emitters"):
		var es := s.derive("emitters")
		var n := es.range_i(2, 3)
		var el := es.range_f(4.0, 7.0) * k
		var ew := es.range_f(1.4, 2.0) * k
		for side in 2:
			var lead: Array = leads[side]
			for j in n:
				var at: Vector2 = (lead[0] as Vector2).lerp(lead[1], lerpf(0.35, 0.9, float(j) / maxi(n - 1, 1)))
				at.y -= 1.0 * k
				p.lathe(at.x, at.y, at.y + el, PackedFloat32Array([ew, ew, ew * 0.9, ew * 0.8]), 0.7, 0.8)
				p.ellipse(at.x, at.y + el, ew * 0.9, 1.4 * k, 1.5, 0.3, Painter.GLOW)
				if side == 0:
					p.muzzles.append(Vector2(at.x, at.y + el + 1.0 * k))

	# Spice: tentacles from the hull's sides, spreading outwards; the front
	# ones curl forward (down), the back ones curl back (up).
	if extras.has("tentacles"):
		var ts := s.derive("tentacles")
		var n := ts.range_i(2, 3)
		var curl := ts.range_f(0.6, 1.2)
		for j in n:
			var f := float(j) / maxi(n - 1, 1)
			var start := Vector2(cx - hull_w * 0.4, lerpf(y0, y1, lerpf(0.3, 0.75, f)))
			var length := ts.range_f(13.0, 19.0) * k
			var bend := lerpf(-0.55, 0.6, f) * curl
			var pts := PackedVector2Array()
			var pos := start
			pts.append(pos)
			for q in range(1, 7):
				var t := q / 6.0
				var ang := PI + bend * t * 1.6
				pos += Vector2(cos(ang), -sin(ang)) * length / 6.0
				pts.append(Vector2(maxf(pos.x, 2.5 * k), clampf(pos.y, 2.5 * k, canvas - 2.5 * k)))
			p.tentacle(pts, 2.6 * k, 1.0 * k, 0.5, Painter.ACCENT2, true)
			p.tentacle(_mirror(pts, canvas), 2.6 * k, 1.0 * k, 0.5, Painter.ACCENT2, true)

	# Engines at the back (top) with glowing exhaust.
	var engine: String = _pick(s.derive("engine/type"), plan.engines)
	var en := s.derive("engine/shape")
	var ew2 := en.range_f(2.4, 3.6) * k
	var el2 := en.range_f(10.0, 15.0) * k
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var ex: float
		var ey: float
		var w := ew2
		var l := el2
		match engine:
			"tips":
				ex = (tips[side] as Vector2).x - sx * w * 0.5
				ey = (tips[side] as Vector2).y - l * 0.5
			"flanks":
				ex = cx + sx * (maxf(hull_w * 0.75, body_w * 0.55 if has_body else 0.0) + w * 0.5)
				ey = y0 - 1.0 * k
			_:
				ex = cx + sx * (hull_w * 0.35)
				ey = y0 - 3.0 * k
				w *= 0.8
				l *= 0.6
		var pod := p.lathe(ex, ey, ey + l, PackedFloat32Array([0.75 * w, w, w, 0.95 * w, 0.6 * w]), 0.8, 1.2)
		p.line(pod, Vector2(ex - w, ey + l * 0.45), Vector2(ex + w, ey + l * 0.45), &"groove")
		p.line(pod, Vector2(ex - w, ey + l * 0.65), Vector2(ex + w, ey + l * 0.65), &"groove")
		p.ellipse(ex, ey + 1.0 * k, w * 0.8, 1.8 * k, 1.7, 0.3, Painter.GLOW)
		if side == 0:
			p.exhausts.append(Vector2(ex, ey))

	# Spice: crystal shards growing out of the sides.
	if extras.has("crystals"):
		var cs := s.derive("crystals")
		for j in cs.range_i(2, 4):
			var base := Vector2(cx - hull_w * 0.5, lerpf(y0, y1, cs.range_f(0.2, 0.8)))
			var ang := cs.range_f(-0.7, 0.6) + PI
			var length := (cs.range_f(10.0, 16.0) + (body_w - hull_w * 0.5 if has_body else 0.0)) * k
			var width := cs.range_f(2.5, 4.5) * k
			var dir := Vector2(cos(ang), sin(ang))
			var side_v := Vector2(-dir.y, dir.x) * width
			var tip := base + dir * length
			tip.x = maxf(tip.x, 2.5 * k)
			var shard := PackedVector2Array([base - side_v * 0.5, base + dir * length * 0.35 - side_v,
				tip, base + dir * length * 0.35 + side_v, base + side_v * 0.5])
			# Above the armour body, below the hull.
			p.plate(shard, 1.2, width * 0.9, Painter.ACCENT2, Vector2(0, -0.1))
			p.plate(_mirror(shard, canvas), 1.2, width * 0.9, Painter.ACCENT2, Vector2(0, -0.1))

	# Broad armour body under the hull.
	if has_body:
		var bp := PackedVector2Array()
		var half: Array = BODIES[body_name]
		for q in half:
			bp.append(Vector2(cx + q[0] * body_w, lerpf(y0, y1, q[1])))
		for j in range(half.size() - 2, 0, -1):
			bp.append(Vector2(cx - half[j][0] * body_w, lerpf(y0, y1, half[j][1])))
		var bid := p.plate(bp, 0.7, 2.8 * k, Painter.METAL, Vector2(0, 0.08))
		circuit_parts[bid] = true
		_panel_lines(p, bid, _inset(bp, 0.72))
		if detail > 0:
			_panel_lines(p, bid, _inset(bp, 0.86))
			_panel_lines(p, bid, _inset(bp, 0.5))
		var bs := s.derive("body/plates")
		for g in bs.range_i(1, 2):
			p.groove_row(roundi(lerpf(y0, y1, bs.range_f(0.25, 0.75))), bid)
		if extras.has("plating"):
			# Tank: layered armour plates on the body's flanks.
			for side in 2:
				var sx := -1.0 if side == 0 else 1.0
				for j in 2:
					var py := lerpf(y0, y1, 0.3 + 0.25 * j)
					var px := cx + sx * body_w * 0.62
					var w := body_w * 0.32
					var h := hull_len * 0.11
					p.plate(PackedVector2Array([Vector2(px - w, py - h), Vector2(px + w, py - h),
						Vector2(px + w * 0.8, py + h), Vector2(px - w * 0.8, py + h)]), 1.0, 1.6 * k,
						Painter.ARMOUR if j == 0 else Painter.METAL, Vector2(sx * 0.1, -0.1))

	# Threat: cannons beside the nose, muzzles forward.
	if extras.has("cannons"):
		var cn := s.derive("cannons")
		var cw := cn.range_f(2.0, 3.0) * k
		var cl := cn.range_f(12.0, 18.0) * k
		var off := hull_w * cn.range_f(0.55, 0.85) + cw
		for side in 2:
			var sx := -1.0 if side == 0 else 1.0
			var bx := cx + sx * off
			var by := lerpf(y0, y1, 0.45)
			var barrel := p.lathe(bx, by, by + cl, PackedFloat32Array([cw * 1.3, cw, cw, cw * 0.85, cw * 0.85]), 1.3, 1.0)
			p.line(barrel, Vector2(bx - cw, by + cl * 0.35), Vector2(bx + cw, by + cl * 0.35), &"groove")
			p.line(barrel, Vector2(bx - cw, by + cl * 0.7), Vector2(bx + cw, by + cl * 0.7), &"groove")
			p.ellipse(bx, by + cl, cw * 0.8, 1.5 * k, 2.4, 0.3, Painter.GLOW)
			if side == 0:
				p.muzzles.append(Vector2(bx, by + cl + 1.0 * k))

	# The hull, on top.
	var facet_odds: float = maxf(plan.get("facets", fac.facets), 0.5 if detail > 0 else 0.0)
	var facets := 2 if s.derive("hull/facets").next_float() < facet_odds else 0
	var hull := p.lathe(cx, y0, y1, prof, 1.0, 2.4, Painter.METAL, 0.0, facets)
	circuit_parts[hull] = true
	var gs := s.derive("hull/grooves")
	for g in gs.range_i(2, 4) + detail:
		p.groove_row(roundi(lerpf(y0, y1, gs.range_f(0.12, 0.85))), hull)
	p.line(hull, Vector2(cx - 0.5, y0 + 3.0 * k), Vector2(cx - 0.5, y1 - 5.0 * k), &"ridge")
	if detail > 0:
		# Side seams down the hull, splitting it into plates.
		for sx in [-1.0, 1.0]:
			p.line(hull, Vector2(cx + sx * hull_w * 0.45, y0 + 3.0 * k), Vector2(cx + sx * hull_w * 0.3, y1 - 6.0 * k), &"groove")
	if s.derive("hull/spine").next_float() < 0.3:
		p.paint_rect(Rect2i(roundi(cx) - 1, roundi(y0 + 2.0 * k), 2, roundi(hull_len * 0.3)), Painter.ACCENT, hull)
	var hs := s.derive("hull/studs")
	var hstuds := []
	for g in hs.range_i(1, 3) + detail * 4:
		hstuds.append(Vector2(cx - hull_w * hs.range_f(0.3, 0.6), lerpf(y0, y1, hs.range_f(0.15, 0.85))))
	p.studs(hull, hstuds)

	# Nose prongs pointing forward (down).
	if s.derive("prongs").next_float() < float(plan.prongs):
		var pl := _range(s.derive("prongs/len"), plan.prong_len, k)
		for side in 2:
			var sx := -1.0 if side == 0 else 1.0
			var a := Vector2(cx + sx * hull_w * 0.45, lerpf(y0, y1, 0.8))
			p.strut(a, a + Vector2(sx * 1.5 * k, pl), 2.2 * k, 0.9)
			if side == 0:
				p.muzzles.append(a + Vector2(sx * 1.5 * k, pl + 1.0 * k))

	# Shoulder armour over the wing roots.
	if s.derive("armour").next_float() < float(plan.armour):
		var ay := lerpf(y0, y1, 0.3)
		for sx in [-1.0, 1.0]:
			var arm := p.ellipse(cx + sx * hull_w * 0.75, ay, hull_w * 0.45, hull_w * 0.75, 1.6, 1.4, Painter.ARMOUR)
			p.line(arm, Vector2(cx + sx * hull_w * 0.5, ay), Vector2(cx + sx * hull_w, ay), &"groove")

	# 128 px designs: tiled armour plates everywhere and an inlaid core channel.
	if detail > 0:
		var tile := s.derive("tiles")
		var cell := tile.range_f(3.5, 5.0) * k
		p.tile_cells(circuit_parts.duplicate(), cell, tile)
		var channel: String = _pick(tile.derive("channel"), ["slit", "diamond", "twin", "chest", "none"])
		var ca := lerpf(y0, y1, tile.range_f(0.08, 0.3))
		var cb := lerpf(y0, y1, tile.range_f(0.7, 0.92))
		match channel:
			"slit":
				p.inlay(hull, cx, ca, cb, _scaled([0.15, 0.4, 0.5, 0.45, 0.3, 0.1], hull_w), Painter.ACCENT2,
					Painter.ACCENT, cell * 0.55, tile.derive("inlay"))
			"diamond":
				p.inlay(hull, cx, ca, cb, _scaled([0.05, 0.35, 0.62, 0.35, 0.05], hull_w), Painter.ACCENT2,
					Painter.ACCENT, cell * 0.55, tile.derive("inlay"))
			"chest":
				p.inlay(hull, cx, lerpf(y0, y1, 0.3), lerpf(y0, y1, 0.62), _scaled([0.3, 0.62, 0.62, 0.3], hull_w),
					Painter.ACCENT2, Painter.ACCENT, cell * 0.55, tile.derive("inlay"))
			"twin":
				for sx in [-1.0, 1.0]:
					p.inlay(hull, cx + sx * hull_w * 0.33, ca, cb, _scaled([0.05, 0.16, 0.18, 0.16, 0.05], hull_w),
						Painter.ACCENT2, Painter.ACCENT, cell * 0.5, tile.derive("inlay"))

	# Glowing circuit traces: a few branching runs from the hull outwards.
	var ct := s.derive("circuits")
	var density: float = clampf(float(fac.circuits) + ct.range_f(-0.25, 0.25), 0.0, 1.0)
	for c in roundi(lerpf(1.0, 3.6, density)) + detail:
		var start := Vector2(cx - ct.range_f(1.5, hull_w * 0.6), lerpf(y0, y1, ct.range_f(0.15, 0.8)))
		p.circuit(_circuit_path(ct, start, cx, k), circuit_parts)

	# Canopy, glowing core or eye.
	var core: String = _prefer(s.derive("core/type"), fac.core, plan.cores)
	var cs2 := s.derive("core/shape")
	var cy := lerpf(y0, y1, cs2.range_f(0.45, 0.62))
	var cw2 := maxf(hull_w, 7.0 * k) * (1.25 if role == &"tank" else 1.0)
	if extras.has("ring"):
		# Spice: a ring around the core.
		p.ring(cx, cy, cw2 * cs2.range_f(0.9, 1.2), 2.6 * k, 2.2, Painter.ACCENT2)
	match core:
		"canopy":
			var r := cw2 * cs2.range_f(0.42, 0.55)
			p.ellipse(cx, cy, r, r * 1.6, 2.8, 1.0, Painter.GLASS)
		"core":
			var r := cw2 * cs2.range_f(0.45, 0.6)
			p.ellipse(cx, cy, r + 1.5 * k, r + 1.5 * k, 2.6, 0.5, Painter.ARMOUR)
			p.ellipse(cx, cy, r, r, 2.9, 0.6, Painter.GLOW)
		_:
			var r := cw2 * cs2.range_f(0.35, 0.5)
			p.ellipse(cx, cy, r * 1.5, r * 1.1, 2.8, 0.6, Painter.GLASS)
			p.ellipse(cx, cy, r * 0.6, r * 0.6, 3.2, 0.3, Painter.GLOW2 if lights2 else Painter.GLOW)
	if p.muzzles.is_empty():
		p.muzzles.append(Vector2(cx, y1 + 1.0 * k))
	p.symmetrize()
	p.prune()
	return p


## A mini-boss (drawn at 128 px): a saucer, an armoured orb, a creature or a
## carrier ship. Its hitbox is the sprite's opaque bounds (Painter.opaque_rect).
static func mini_boss(s: PixelGenSeedStream, fac: Dictionary, canvas := 128) -> Painter:
	var kind := _mini_kind(s, fac)
	match kind:
		"saucer":
			return _saucer(s, fac, canvas)
		"orb":
			return _orb(s, fac, canvas)
		"creature":
			return _creature(s, fac, canvas)
	return ship(&"tank", CARRIER_PLAN, s.derive("carrier"), fac, canvas, 2)


## Points around an ellipse, mirror-symmetric about the vertical axis.
static func _around(cx: float, cy: float, rx: float, ry: float, n: int, offset := 0.0) -> Array:
	var out := []
	for j in n:
		var a := PI * 0.5 + TAU * (j + offset) / n
		out.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return out


static func _ellipse_line(p: Painter, id: int, cx: float, cy: float, rx: float, ry: float, mode := &"groove") -> void:
	var pts: Array = _around(cx, cy, rx, ry, maxi(16, ceili(rx * 3.0)))
	for j in pts.size():
		p.line(id, pts[j], pts[(j + 1) % pts.size()], mode)


## A disc with a raised ring, a dome, pods round the rim and guns underneath.
static func _saucer(s: PixelGenSeedStream, fac: Dictionary, canvas: int) -> Painter:
	var p := Painter.new(canvas)
	var k := canvas / 64.0
	var cx := canvas * 0.5
	var g := s.derive("shape")
	var cy := cx + g.range_f(-2.0, 1.0) * k
	var rx := g.range_f(25.0, 29.0) * k
	var ry := rx * g.range_f(0.62, 0.82)
	var parts := {}
	# Rim pods first, so the disc covers their inner half.
	var n: int = _pick(g, [6, 8, 10])
	for c in _around(cx, cy, rx * 0.95, ry * 0.95, n, 0.5):
		var pod := p.ellipse(c.x, c.y, 3.2 * k, 3.2 * k, 0.4, 1.2, Painter.ARMOUR)
		p.ellipse(c.x, c.y, 1.4 * k, 1.4 * k, 1.8, 0.3, Painter.GLOW2 if fac.lights2 else Painter.GLOW)
	var disc := p.ellipse(cx, cy, rx, ry, 0.5, 1.4, Painter.METAL, 0.55)
	parts[disc] = true
	_ellipse_line(p, disc, cx, cy, rx * 0.82, ry * 0.82)
	_ellipse_line(p, disc, cx, cy, rx * 0.45, ry * 0.45)
	for c in _around(cx, cy, rx * 0.64, ry * 0.64, n):
		p.line(disc, Vector2(cx, cy).lerp(c, 0.72), Vector2(cx, cy).lerp(c, 1.25), &"groove")
	if g.next_float() < 0.6:
		p.ring(cx, cy, rx * 0.6, 2.6 * k, 1.9, Painter.ACCENT if fac.has2 else Painter.METAL)
	# Guns under the front rim.
	var gw := g.range_f(2.0, 2.8) * k
	for sx in [-1.0, 1.0]:
		var bx: float = cx + sx * rx * 0.35
		var by := cy + ry * 0.55
		p.lathe(bx, by, by + 12.0 * k, PackedFloat32Array([gw * 1.3, gw, gw, gw * 0.85]), 2.0, 1.0)
		p.ellipse(bx, by + 12.0 * k, gw * 0.8, 1.5 * k, 3.0, 0.3, Painter.GLOW)
		if sx < 0.0:
			p.muzzles.append(Vector2(bx, by + 13.0 * k))
	# Exhausts at the back rim.
	for sx in [-1.0, 1.0]:
		var e := Vector2(cx + sx * rx * 0.3, cy - ry * 0.9)
		p.ellipse(e.x, e.y, 2.4 * k, 1.8 * k, 1.9, 0.3, Painter.GLOW)
		if sx < 0.0:
			p.exhausts.append(e)
	p.tile_cells({disc: true}, g.range_f(3.5, 5.0) * k, s.derive("tiles"))
	var dome := p.ellipse(cx, cy, rx * 0.38, ry * 0.42, 2.2, 3.0, Painter.METAL)
	parts[dome] = true
	_circuits(p, s.derive("circuits"), fac, parts, cx, cy, rx * 0.4, ry * 0.8, 4)
	_centre(p, s.derive("core"), fac, cx, cy + 1.0 * k, rx * 0.22, 3.6)
	p.symmetrize()
	p.prune()
	return p


## A sphere with armour plates, an equator band, spikes and a big eye.
static func _orb(s: PixelGenSeedStream, fac: Dictionary, canvas: int) -> Painter:
	var p := Painter.new(canvas)
	var k := canvas / 64.0
	var cx := canvas * 0.5
	var g := s.derive("shape")
	var r := g.range_f(20.0, 25.0) * k
	var cy := cx + g.range_f(-1.0, 1.0) * k
	# Spikes radiating out, under the sphere.
	var n: int = _pick(g, [6, 8, 10, 12])
	var sl := g.range_f(7.0, 11.0) * k
	for c in _around(cx, cy, r * 0.9, r * 0.9, n, 0.5):
		var dir: Vector2 = (c - Vector2(cx, cy)).normalized()
		p.strut(c, c + dir * sl, 3.0 * k, 0.4)
		p.ellipse(c.x + dir.x * sl, c.y + dir.y * sl, 1.2 * k, 1.2 * k, 0.8, 0.2, Painter.GLOW2 if fac.lights2 else Painter.GLOW)
	# Side engines.
	for sx in [-1.0, 1.0]:
		var ex: float = cx + sx * r * 0.75
		var ey := cy - r * 1.05
		p.lathe(ex, ey, ey + 12.0 * k, PackedFloat32Array([2.4 * k, 3.0 * k, 3.0 * k, 2.4 * k]), 0.6, 1.2)
		p.ellipse(ex, ey + 1.0 * k, 2.4 * k, 1.6 * k, 1.8, 0.3, Painter.GLOW)
		if sx < 0.0:
			p.exhausts.append(Vector2(ex, ey))
	var orb := p.ellipse(cx, cy, r, r, 1.0, 3.5, Painter.METAL)
	var parts := {orb: true}
	_ellipse_line(p, orb, cx, cy, r * 0.72, r * 0.72)
	p.groove_row(roundi(cy - r * 0.15), orb)
	p.groove_row(roundi(cy + r * 0.15), orb)
	# Armour plates on the four diagonals.
	for c in _around(cx, cy, r * 0.62, r * 0.62, 4, 0.5):
		var d: Vector2 = (c - Vector2(cx, cy)).normalized()
		var t := Vector2(-d.y, d.x)
		var w := r * 0.32
		var pl := p.plate(PackedVector2Array([c - t * w - d * w * 0.6, c + t * w - d * w * 0.6,
			c + t * w * 0.7 + d * w * 0.7, c - t * w * 0.7 + d * w * 0.7]), 3.6, 1.8 * k, Painter.ARMOUR, d * 0.25)
		parts[pl] = true
	p.tile_cells(parts.duplicate(), g.range_f(3.5, 5.0) * k, s.derive("tiles"))
	if g.next_float() < 0.5:
		p.ring(cx, cy, r * 0.55, 2.4 * k, 3.6, Painter.ACCENT2 if fac.has2 else Painter.METAL)
	p.muzzles.append(Vector2(cx, cy + r + 1.0 * k))
	_circuits(p, s.derive("circuits"), fac, parts, cx, cy, r * 0.3, r * 0.8, 4)
	_centre(p, s.derive("core"), fac, cx, cy, r * 0.32, 4.4)
	p.symmetrize()
	p.prune()
	return p


## An organic body with a big eye, mandibles and tentacles all around.
static func _creature(s: PixelGenSeedStream, fac: Dictionary, canvas: int) -> Painter:
	var p := Painter.new(canvas)
	var k := canvas / 64.0
	var cx := canvas * 0.5
	var g := s.derive("shape")
	var rx := g.range_f(15.0, 19.0) * k
	var ry := g.range_f(17.0, 22.0) * k
	var cy := cx - g.range_f(1.0, 4.0) * k
	var skin := Painter.ACCENT2 if g.next_float() < 0.5 else Painter.METAL
	# Tentacles from the lower half, spreading out and curling.
	var n := g.range_i(3, 5)
	for j in n:
		var f := float(j) / maxi(n - 1, 1)
		var ang0 := lerpf(PI * 0.55, PI * 1.25, f)
		var start := Vector2(cx + cos(ang0) * rx * 0.7, cy + sin(PI - ang0) * ry * 0.7 * -1.0 + ry * 0.3)
		start.x = minf(start.x, cx - 3.0 * k)
		var length := g.range_f(18.0, 26.0) * k
		var bend := g.range_f(0.4, 0.9) * (1.0 if f < 0.5 else -1.0)
		var pts := PackedVector2Array([start])
		var pos := start
		var heading := Vector2(cos(ang0 + PI * 0.5), sin(ang0 + PI * 0.5))
		heading = Vector2(-absf(heading.x) - 0.3, heading.y).normalized()
		for q in range(1, 8):
			heading = heading.rotated(bend * 0.25)
			pos += heading * length / 7.0
			pts.append(Vector2(clampf(pos.x, 3.0 * k, cx - 1.0), clampf(pos.y, 3.0 * k, canvas - 3.0 * k)))
		p.tentacle(pts, 3.6 * k, 1.2 * k, 0.5, Painter.ACCENT2, true)
		p.tentacle(_mirror(pts, canvas), 3.6 * k, 1.2 * k, 0.5, Painter.ACCENT2, true)
	# Mandibles at the front.
	var ml := g.range_f(8.0, 13.0) * k
	for sx in [-1.0, 1.0]:
		var a := Vector2(cx + sx * rx * 0.45, cy + ry * 0.75)
		p.strut(a, a + Vector2(sx * 2.0 * k, ml), 3.4 * k, 1.0, Painter.METAL)
		if sx < 0.0:
			p.muzzles.append(a + Vector2(-2.0 * k, ml + 1.0 * k))
	var body := p.ellipse(cx, cy, rx, ry, 1.2, 3.0, skin)
	var parts := {body: true}
	for t in [0.3, 0.55, 0.78]:
		p.groove_row(roundi(lerpf(cy - ry, cy + ry, t)), body)
	# Carapace plates on the back.
	var cp := p.ellipse(cx, cy - ry * 0.4, rx * 0.75, ry * 0.45, 2.2, 2.0, Painter.METAL if skin == Painter.ACCENT2 else Painter.ARMOUR)
	p.groove_col(roundi(cx), cp, roundi(cy - ry * 0.85), roundi(cy))
	parts[cp] = true
	p.tile_cells(parts.duplicate(), g.range_f(3.0, 4.5) * k, s.derive("tiles"))
	_circuits(p, s.derive("circuits"), fac, parts, cx, cy, rx * 0.4, ry * 0.7, 2)
	# The eye.
	var er := rx * g.range_f(0.4, 0.55)
	p.ellipse(cx, cy + ry * 0.2, er + 1.5 * k, er + 1.5 * k, 3.4, 0.5, Painter.ARMOUR)
	p.ellipse(cx, cy + ry * 0.2, er, er, 3.6, 0.8, Painter.GLASS)
	p.ellipse(cx, cy + ry * 0.2, er * 0.45, er * 0.45, 4.6, 0.3, Painter.GLOW)
	p.symmetrize()
	p.prune()
	return p


## Glowing traces running out from the middle over the given parts.
static func _circuits(p: Painter, s: PixelGenSeedStream, fac: Dictionary, parts: Dictionary,
		cx: float, cy: float, rx: float, ry: float, base: int) -> void:
	var k := p.size / 64.0
	for c in base + roundi(float(fac.circuits) * 3.0):
		var start := Vector2(cx - s.range_f(1.5, rx), cy + s.range_f(-ry, ry))
		p.circuit(_circuit_path(s, start, cx, k), parts)


## The centrepiece: the faction's core, eye or canopy, big.
static func _centre(p: Painter, s: PixelGenSeedStream, fac: Dictionary, cx: float, cy: float, r: float, z: float) -> void:
	var k := p.size / 64.0
	match fac.core:
		"canopy":
			p.ellipse(cx, cy, r, r * 1.3, z, 1.2, Painter.GLASS)
		"eye":
			p.ellipse(cx, cy, r * 1.3, r, z, 0.6, Painter.GLASS)
			p.ellipse(cx, cy, r * 0.5, r * 0.5, z + 0.4, 0.3, Painter.GLOW2 if fac.lights2 else Painter.GLOW)
		_:
			p.ellipse(cx, cy, r + 1.5 * k, r + 1.5 * k, z, 0.5, Painter.ARMOUR)
			p.ellipse(cx, cy, r, r, z + 0.3, 0.6, Painter.GLOW)
