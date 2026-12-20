@tool
class_name PixelGenAlienKit
extends RefCounted
## Enemies assembled from a drawn part kit (docs/pixellab-part-prompts.md).
##
## The kit is a folder with S/ (parts for 64 px regulars) and L/ (128 px elites
## and mini-bosses). Each PNG is a sheet of parts of one kind, named by part
## number: S1_* hulls, S2_* organic bodies, S3_* wings, S4_* engine pods,
## S5_* weapons, S6_* claws, S7_* tentacles, S8_* cores, S9_* spikes,
## S10_* armour plates, L11_* mini-boss centrepieces. Sheets are cut into parts
## along empty rows and columns, so any layout works.
##
## Parts are drawn facing down, lit from the top-left, in gunmetal grey with
## cyan glow and magenta organic parts. Paired parts are the left one, with
## their root on the right edge.
##
## A design is: a body (hull or organic body) chosen for its role, a pair of
## add-ons (mirrored) tucked behind its edges, then recoloured: cyan to the
## accent, magenta to the second accent, grey to the faction's metal.
## Every choice comes from a named PixelGenSeedStream key.

const Plans := preload("res://addons/pixelgen/enemies/alien_plans.gd")

const DEFAULT_DIR := "res://part_library"
const KINDS := {1: &"hull", 2: &"body", 3: &"wing", 4: &"engine", 5: &"weapon", 6: &"claw",
	7: &"tentacle", 8: &"core", 9: &"spike", 10: &"plate", 11: &"centre"}
## Kinds left out: the small weapons are too small to read.
const SKIP := {"S5": true}
## Which add-ons each body type takes.
const MECH_ADDONS: Array[StringName] = [&"engine", &"wing", &"plate", &"spike", &"weapon"]
const ORGANIC_ADDONS: Array[StringName] = [&"claw", &"tentacle", &"spike"]
## Per role: add-on kinds it likes, the chance of having add-ons at all, and
## how many pairs at most.
const ROLE_ADDONS := {
	&"grunt": {"kinds": [&"engine", &"wing", &"spike", &"claw"], "chance": 0.55, "pairs": 1},
	&"spreader": {"kinds": [&"wing", &"plate", &"weapon", &"tentacle"], "chance": 0.85, "pairs": 1},
	&"tank": {"kinds": [&"plate", &"engine", &"claw"], "chance": 0.8, "pairs": 2},
	&"threat": {"kinds": [&"spike", &"weapon", &"claw", &"engine"], "chance": 0.85, "pairs": 1},
	&"spice": {"kinds": [&"tentacle", &"claw", &"spike"], "chance": 0.85, "pairs": 1},
	&"mini_boss": {"kinds": [&"plate", &"claw", &"spike", &"engine", &"tentacle"], "chance": 0.6, "pairs": 1},
}
## Where an add-on of each kind joins the body: a range of the body's height
## (0 = top, the engine end; 1 = bottom, the nose).
const ATTACH := {
	&"engine": [0.12, 0.35], &"wing": [0.3, 0.55], &"plate": [0.2, 0.5], &"spike": [0.3, 0.7],
	&"weapon": [0.45, 0.7], &"claw": [0.65, 0.85], &"tentacle": [0.3, 0.6],
}
## Planet groups: how likely a faction's bodies are organic.
const ORGANIC_LEAN := {&"giants": 0.75, &"phenomena": 0.65, &"barren": 0.35, &"small_bodies": 0.35,
	&"worlds": 0.4, &"artificial": 0.1, &"stars": 0.15}
## Hue of the kit's colour keys (cyan glow, magenta organic).
const KEY_CYAN := 0.5
const KEY_MAGENTA := 0.87

## The kit folder. Change it before rendering; reload() drops the cache.
static var dir := DEFAULT_DIR
static var _kits := {}
static var _choices := {}


## The kit in `folder` (default: dir), loaded once: {"S": {kind: [part]},
## "L": {...}, "count": n}. A part is a Dictionary: img (Image, trimmed), kind,
## w, h, fill, aspect, organic, glow, batch, root_y, id.
static func kit(folder := "") -> Dictionary:
	if folder.is_empty():
		folder = dir
	if not _kits.has(folder):
		_kits[folder] = _load(folder)
	return _kits[folder]


## Whether `folder` holds a usable kit (bodies for both sizes).
static func available(folder := "") -> bool:
	var k := kit(folder)
	return int(k.count) > 0 and _bodies(k, "S").size() > 0 and _bodies(k, "L").size() > 0


static func reload() -> void:
	_kits.clear()
	_choices.clear()


static func _load(folder: String) -> Dictionary:
	var out := {"S": {}, "L": {}, "count": 0}
	for size in ["S", "L"]:
		var sub := folder.path_join(size)
		var names := {}
		var d := DirAccess.open(sub)
		if d == null:
			continue
		for f in d.get_files():
			# Exported apps list "x.png.import" instead of "x.png".
			var name := f.trim_suffix(".import").trim_suffix(".remap")
			if name.get_extension().to_lower() == "png":
				names[name] = true
		var sorted: Array = names.keys()
		sorted.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		for name: String in sorted:
			var m := RegEx.create_from_string("^([SL])(\\d+)_").search(name)
			if m == null or m.get_string(1) != size or SKIP.has(size + m.get_string(2)):
				continue
			var kind: StringName = KINDS.get(int(m.get_string(2)), &"")
			if kind == &"":
				continue
			var img := _read(sub.path_join(name))
			if img == null:
				continue
			var parts := cut(img, kind, size + m.get_string(2))
			if not (out[size] as Dictionary).has(kind):
				out[size][kind] = []
			(out[size][kind] as Array).append_array(parts)
			out.count = int(out.count) + parts.size()
	return out


static func _read(path: String) -> Image:
	var img: Image
	var abs := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs) and not abs.begins_with("res://"):
		img = Image.load_from_file(abs)
	elif ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			img = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


## Cuts a sheet into parts along empty rows and columns (recursively), drops
## specks, merged neighbours and parts that break the kind's rules, and
## measures what's left.
static func cut(sheet: Image, kind: StringName, tag := "") -> Array:
	var w := sheet.get_width()
	var data := sheet.get_data()
	var rects: Array[Rect2i] = []
	_xy_cut(data, w, Rect2i(Vector2i.ZERO, sheet.get_size()), rects, 0)
	var top := _runs(data, w, Rect2i(Vector2i.ZERO, sheet.get_size()), true)
	var cell := float(w) / maxi(1, top.size())
	var big := []
	var ws := []
	var hs := []
	for r in rects:
		if r.size.x >= 5 and r.size.y >= 5 and _count(data, w, r) >= 15:
			big.append(r)
			ws.append(r.size.x)
			hs.append(r.size.y)
	if big.is_empty():
		return []
	ws.sort()
	hs.sort()
	var mw: float = ws[ws.size() / 2]
	var mh: float = hs[hs.size() / 2]
	var out := []
	for r: Rect2i in big:
		if r.size.x > mw * 1.6 or r.size.y > mh * 1.6 or r.size.x < mw * 0.45 or r.size.y < mh * 0.45:
			continue
		var p := measure(sheet.get_region(r), kind)
		p.batch = "%s:%d" % [tag, int(r.position.x / (cell * 4.0))]
		p.id = "%s#%d,%d" % [tag, r.position.x, r.position.y]
		if _fits_rules(p):
			out.append(p)
	return out


static func _fits_rules(p: Dictionary) -> bool:
	match p.kind:
		&"core":
			# Round things only (PixelLab sometimes draws tiny ships).
			return p.h <= p.w * 1.2 and p.w <= p.h * 1.2
		&"engine":
			# The exhaust must be at the top (the engine end).
			return p.glow_y < 0.5
	return true


## Features of one part image.
static func measure(img: Image, kind: StringName) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var n := 0
	var cyan := 0
	var mag := 0
	var gy := 0.0
	var root := 0.0
	var root_n := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			n += 1
			if x >= w - 2:
				root += y
				root_n += 1
			match _key(c):
				1:
					cyan += 1
					gy += y
				2:
					mag += 1
	return {"img": img, "kind": kind, "w": w, "h": h, "n": n,
		"fill": float(n) / (w * h), "aspect": float(w) / h,
		"organic": float(mag) / maxi(1, n), "glow": float(cyan) / maxi(1, n),
		"glow_y": (gy / cyan / h) if cyan > 0 else 0.5,
		"root_y": int(root / root_n) if root_n > 0 else h / 2, "batch": "", "id": ""}


## 0 = metal / outline, 1 = cyan key (accent), 2 = magenta key (second accent).
static func _key(c: Color) -> int:
	if c.s < 0.25 or c.v < 0.2:
		return 0
	return 1 if _hue_dist(c.h, KEY_CYAN) <= _hue_dist(c.h, KEY_MAGENTA) else 2


static func _hue_dist(a: float, b: float) -> float:
	var d := absf(a - b)
	return minf(d, 1.0 - d)


static func _xy_cut(data: PackedByteArray, w: int, r: Rect2i, out: Array[Rect2i], depth: int) -> void:
	var cols := _runs(data, w, r, true)
	if cols.is_empty():
		return
	if cols.size() > 1 and depth < 16:
		for c: Vector2i in cols:
			_xy_cut(data, w, Rect2i(c.x, r.position.y, c.y, r.size.y), out, depth + 1)
		return
	r = Rect2i(cols[0].x, r.position.y, cols[0].y, r.size.y)
	var rows := _runs(data, w, r, false)
	if rows.size() > 1 and depth < 16:
		for c: Vector2i in rows:
			_xy_cut(data, w, Rect2i(r.position.x, c.x, r.size.x, c.y), out, depth + 1)
		return
	out.append(Rect2i(r.position.x, rows[0].x, r.size.x, rows[0].y))


## Runs of non-empty columns (or rows) inside r, as Vector2i(start, length).
static func _runs(data: PackedByteArray, w: int, r: Rect2i, columns: bool) -> Array:
	var out := []
	var start := -1
	var a0 := r.position.x if columns else r.position.y
	var a1 := r.end.x if columns else r.end.y
	for a in range(a0, a1 + 1):
		var full := false
		if a < a1:
			if columns:
				for y in range(r.position.y, r.end.y):
					if data[(y * w + a) * 4 + 3] > 127:
						full = true
						break
			else:
				for x in range(r.position.x, r.end.x):
					if data[(a * w + x) * 4 + 3] > 127:
						full = true
						break
		if full and start < 0:
			start = a
		elif not full and start >= 0:
			out.append(Vector2i(start, a - start))
			start = -1
	return out


static func _count(data: PackedByteArray, w: int, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if data[(y * w + x) * 4 + 3] > 127:
				n += 1
	return n


static func _bodies(k: Dictionary, size: String) -> Array:
	var s: Dictionary = k.get(size, {})
	var out := []
	out.append_array(s.get(&"hull", []))
	out.append_array(s.get(&"body", []))
	return out


# --- Assembly -----------------------------------------------------------------

## A finished sprite, like PixelGenAlienPlans.render (same roles, seeds and
## opts), or null when there is no kit.
static func render(role: StringName, random_seed: int, accent_hue: float, canvas := 64, frame := 0, opts := {}) -> Image:
	var k := kit(String(opts.get("kit_dir", "")))
	if not available(String(opts.get("kit_dir", ""))):
		return null
	var big := role == &"mini_boss" or role.begins_with("elite_")
	var size := "L" if big else "S"
	var c := canvas * 2 if big else canvas
	var fac := Plans.faction(random_seed, opts)
	var shape_seed := int((opts.get("variants", {}) as Dictionary).get(String(role), random_seed))
	var s := PixelGenSeedStream.new(shape_seed, "kit/" + role)
	var base := _base(role)
	var body: Dictionary
	if role == &"mini_boss":
		body = _centre(k, s, random_seed, opts)
	if body.is_empty():
		body = _choose_body(k, size, role, random_seed, opts)
	var img := _assemble(k, size, body, base, s, fac, c)
	var keys := _recolour(img, fac, accent_hue, base, big)
	if frame == 1:
		_fire(img, keys, accent_hue, big)
	return img


## The regular role an elite or mini-boss is built like.
static func _base(role: StringName) -> StringName:
	if role == &"mini_boss":
		return &"mini_boss"
	if Plans.ELITE_PLANS.has(role):
		return (Plans.ELITE_PLANS[role] as Dictionary).base
	return role if ROLE_ADDONS.has(role) else &"grunt"


## How organic the faction is (0..1).
static func _lean(random_seed: int, opts: Dictionary) -> float:
	var fam := StringName(opts.get("family", &""))
	if ORGANIC_LEAN.has(fam):
		return ORGANIC_LEAN[fam]
	return PixelGenSeedStream.new(random_seed, "kit/lean").range_f(0.15, 0.65)


## The body for one role. First every role of this size gets its body from the
## roster seed, in turn, so no two share one. A slot with its own shape seed
## (opts.variants) then picks again from that seed, avoiding the other roles'
## roster-seed bodies. So changing one slot never changes another.
static func _choose_body(k: Dictionary, size: String, role: StringName, random_seed: int, opts: Dictionary) -> Dictionary:
	var roles: Array = Plans.ROLES if size == "S" else Plans.ELITE_ROLES.duplicate()
	if size == "L":
		roles.append(&"mini_boss")
	var key := "%s|%d|%s|%s" % [size, random_seed, opts.get("family", ""), opts.get("kit_dir", "")]
	var pool := _bodies(k, size)
	var lean := _lean(random_seed, opts)
	var fs := PixelGenSeedStream.new(random_seed, "kit/faction")
	var hulls: Array = (k[size] as Dictionary).get(&"hull", [])
	var orgs: Array = (k[size] as Dictionary).get(&"body", [])
	var anchors := {
		&"hull": hulls[fs.derive("hull").range_i(0, hulls.size() - 1)] if not hulls.is_empty() else {},
		&"body": orgs[fs.derive("body").range_i(0, orgs.size() - 1)] if not orgs.is_empty() else {},
	}
	if not _choices.has(key):
		var used := {}
		var picks := {}
		for r: StringName in roles:
			var best := _pick_body(pool, r, random_seed, size, lean, anchors, used)
			used[best.id] = true
			picks[r] = best
		_choices[key] = picks
	var picks: Dictionary = _choices[key]
	var own := int((opts.get("variants", {}) as Dictionary).get(String(role), random_seed))
	if own == random_seed or not picks.has(role):
		return picks.get(role, picks.values()[0])
	var others := {}
	for r in picks:
		if r != role:
			others[(picks[r] as Dictionary).id] = true
	return _pick_body(pool, role, own, size, lean, anchors, others)


## The best-scoring body for `role` from `shape_seed`, skipping ids in `used`.
static func _pick_body(pool: Array, role: StringName, shape_seed: int, size: String, lean: float,
		anchors: Dictionary, used: Dictionary) -> Dictionary:
	var rs := PixelGenSeedStream.new(shape_seed, "kit/body/" + role)
	var want_organic := rs.next_float() < lean
	var b := _base(role)
	if b == &"spice":
		want_organic = rs.next_float() < clampf(lean + 0.45, 0.0, 0.95)
	elif b == &"threat":
		want_organic = rs.next_float() < lean * 0.5
	var best := {}
	var best_score := -INF
	for p: Dictionary in pool:
		if used.has(p.id):
			continue
		var organic: bool = p.kind == &"body"
		var score := _fit(b, p, size) * 0.7 + (0.9 if organic == want_organic else 0.0)
		var anchor: Dictionary = anchors[p.kind]
		if not anchor.is_empty():
			score += 0.5 if p.batch == anchor.batch else 0.3 * (1.0 - minf(1.0, _distance(p, anchor)))
		score += rs.next_float() * 1.1
		if score > best_score:
			best_score = score
			best = p
	if best.is_empty():
		best = pool[rs.range_i(0, pool.size() - 1)]
	return best


## How well a body suits a role (about 0..1).
static func _fit(role: StringName, p: Dictionary, size: String) -> float:
	var k := 1.0 if size == "S" else 2.0
	var w: float = p.w / k
	var h: float = p.h / k
	match role:
		&"grunt":
			return 1.0 - clampf(absf(w - 34.0) / 16.0, 0.0, 1.0)
		&"spreader":
			return clampf((p.aspect - 0.7) / 0.6, 0.0, 1.0)
		&"tank":
			return clampf((p.fill * w * h - 900.0) / 900.0, 0.0, 1.0)
		&"threat":
			return clampf((1.4 - p.aspect) / 0.7, 0.0, 1.0)
		&"spice":
			return clampf(p.organic * 3.0, 0.0, 1.0)
	return 0.5


static func _distance(a: Dictionary, b: Dictionary) -> float:
	return absf(a.aspect - b.aspect) + absf(a.fill - b.fill) + absf(a.organic - b.organic) * 2.0 \
		+ absf(a.glow - b.glow) * 2.0


## The mini-boss centrepiece: the kind (saucer, orb, ...) steers the pick so
## rosters of one galaxy get different ones.
static func _centre(k: Dictionary, s: PixelGenSeedStream, random_seed: int, opts: Dictionary) -> Dictionary:
	var pool: Array = (k.L as Dictionary).get(&"centre", [])
	if pool.is_empty():
		return {}
	var kind := Plans.mini_kind(random_seed, opts)
	var i := Plans.MINI_BOSSES.find(kind)
	var span := maxf(1.0, float(pool.size()) / Plans.MINI_BOSSES.size())
	var idx := int(i * span + s.derive("pick").next_float() * span) % pool.size()
	return pool[idx]


## Body plus mirrored add-ons, centred in a `canvas` square. Add-ons go behind
## the body, their root tucked under its edge; ones that don't fit are dropped.
static func _assemble(k: Dictionary, size: String, body: Dictionary, role: StringName,
		s: PixelGenSeedStream, fac: Dictionary, canvas: int) -> Image:
	var plan: Dictionary = ROLE_ADDONS.get(role, ROLE_ADDONS[&"grunt"])
	var bimg: Image = body.img
	var addons := []
	var room := canvas - 2
	if s.derive("has_addons").next_float() < plan.chance and body.w < room - 6:
		var allowed: Array[StringName] = ORGANIC_ADDONS if body.kind == &"body" else MECH_ADDONS
		var kinds := []
		for kd: StringName in plan.kinds:
			if allowed.has(kd) and not ((k[size] as Dictionary).get(kd, []) as Array).is_empty():
				if kd == &"wing" and body.w > canvas * 0.55:
					continue
				kinds.append(kd)
		var ks := s.derive("addon_kinds")
		var pairs := ks.range_i(1, plan.pairs)
		for i in mini(pairs, kinds.size()):
			var kd: StringName = kinds.pop_at(ks.range_i(0, kinds.size() - 1))
			var part := _choose_addon(k, size, kd, s.derive("addon/%d" % i), fac, room - body.w)
			if not part.is_empty():
				addons.append(part)
	while true:
		var img := _compose(bimg, addons, s, canvas)
		if img != null:
			return img
		addons.pop_back()
	return null


static func _choose_addon(k: Dictionary, size: String, kind: StringName, s: PixelGenSeedStream,
		_fac: Dictionary, free_w: int) -> Dictionary:
	var pool: Array = (k[size] as Dictionary).get(kind, [])
	var fits := []
	for p: Dictionary in pool:
		# Both sides together, minus the part tucked under the body.
		if 2 * (int(p.w) - _overlap(p)) <= free_w:
			fits.append(p)
	if fits.is_empty():
		return {}
	return fits[s.range_i(0, fits.size() - 1)]


static func _overlap(p: Dictionary) -> int:
	return clampi(int(p.w) / 4, 2, 6)


## Draws body and add-ons; null when the result doesn't fit the canvas.
static func _compose(bimg: Image, addons: Array, s: PixelGenSeedStream, canvas: int) -> Image:
	var big := canvas * 3
	var comp := Image.create_empty(big, big, false, Image.FORMAT_RGBA8)
	var bw := bimg.get_width()
	var bh := bimg.get_height()
	var bpos := Vector2i((big - bw) / 2, (big - bh) / 2)
	for i in addons.size():
		var part: Dictionary = addons[i]
		var pimg: Image = part.img
		var range_: Array = ATTACH.get(part.kind, [0.3, 0.6])
		var y := int(lerpf(range_[0], range_[1], s.derive("attach/%d" % i).next_float()) * (bh - 1))
		var edge := _row_edges(bimg, y)
		if edge.x < 0:
			continue
		var ov := _overlap(part)
		var py: int = bpos.y + y - int(part.root_y)
		var lx: int = bpos.x + edge.x - int(part.w) + ov
		comp.blend_rect(pimg, Rect2i(Vector2i.ZERO, pimg.get_size()), Vector2i(lx, py))
		var flipped := pimg.duplicate() as Image
		flipped.flip_x()
		comp.blend_rect(flipped, Rect2i(Vector2i.ZERO, pimg.get_size()), Vector2i(bpos.x + edge.y + 1 - ov, py))
	comp.blend_rect(bimg, Rect2i(Vector2i.ZERO, bimg.get_size()), bpos)
	var used := comp.get_used_rect()
	if used.size.x > canvas - 2 or used.size.y > canvas - 2:
		return null if not addons.is_empty() else _fit_body(bimg, canvas)
	var out := Image.create_empty(canvas, canvas, false, Image.FORMAT_RGBA8)
	# Centre on the body's middle line, so the sprite stays on Arkerion's axis.
	var cx := bpos.x + bw / 2
	var left := cx - canvas / 2
	var top := used.position.y - (canvas - used.size.y) / 2
	left = clampi(left, used.end.x - canvas, used.position.x)
	out.blit_rect(comp, Rect2i(left, top, canvas, canvas), Vector2i.ZERO)
	return out


## A body bigger than the canvas (shouldn't happen with the sizes in the
## prompt sheet): cropped to the middle.
static func _fit_body(bimg: Image, canvas: int) -> Image:
	var out := Image.create_empty(canvas, canvas, false, Image.FORMAT_RGBA8)
	var src := Rect2i((bimg.get_width() - canvas) / 2, (bimg.get_height() - canvas) / 2, canvas, canvas)
	out.blit_rect(bimg, src, Vector2i.ZERO)
	return out


## Leftmost and rightmost opaque x in row y (-1, -1 when empty).
static func _row_edges(img: Image, y: int) -> Vector2i:
	var l := -1
	var r := -1
	for x in img.get_width():
		if img.get_pixel(x, y).a > 0.5:
			if l < 0:
				l = x
			r = x
	return Vector2i(l, r)


## Recolours the colour keys in place: grey to the faction's metal, cyan to
## the accent, magenta to the second accent. Returns each pixel's key
## (PackedByteArray, 0 metal / 1 accent / 2 second accent; 255 = empty).
static func _recolour(img: Image, fac: Dictionary, accent_hue: float, role: StringName, big: bool) -> PackedByteArray:
	var metal_hue: float = fac.metal_hue
	match int(fac.metal_lean):
		1:
			metal_hue = fposmod(accent_hue + fac.metal_offset, 1.0)
		2:
			metal_hue = fac.warm_hue
	var metal_sat: float = fac.metal_sat
	if metal_hue < 0.2 or metal_hue > 0.9:
		metal_sat = minf(metal_sat, 0.13)
	var a2 := fposmod(accent_hue + fac.accent2, 1.0)
	if not fac.has2 and role != &"spice":
		# One-colour factions: organic parts take a near shade of the accent.
		a2 = fposmod(accent_hue + 0.06, 1.0)
	if big and fac.elite_tint:
		metal_hue = a2 if fac.has2 else accent_hue
		metal_sat = 0.12
	var keys := PackedByteArray()
	keys.resize(img.get_width() * img.get_height())
	keys.fill(255)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var key := _key(c)
			keys[y * img.get_width() + x] = key
			var n: Color
			match key:
				0:
					n = Color.from_hsv(metal_hue, clampf(c.s / 0.15, 0.0, 1.0) * metal_sat, c.v)
				1:
					n = Color.from_hsv(fposmod(accent_hue + (c.h - KEY_CYAN) * 0.5, 1.0), c.s, c.v)
				_:
					var dh := c.h - KEY_MAGENTA
					dh = dh - roundf(dh)
					n = Color.from_hsv(fposmod(a2 + dh * 0.5, 1.0), c.s, c.v)
			img.set_pixel(x, y, Color(n, 1.0))
	return keys


## The firing pose: glow brightens and a muzzle flash shows under the nose.
static func _fire(img: Image, keys: PackedByteArray, accent_hue: float, big: bool) -> void:
	var w := img.get_width()
	for y in img.get_height():
		for x in w:
			if keys[y * w + x] == 1:
				var c := img.get_pixel(x, y)
				if c.v > 0.55:
					img.set_pixel(x, y, Color.from_hsv(c.h, c.s * 0.75, minf(1.0, c.v + 0.2)))
	# The nose: the lowest opaque pixel near the middle line.
	var cx := w / 2
	var bottom := -1
	for y in range(img.get_height() - 1, -1, -1):
		for x in range(cx - 3, cx + 3):
			if img.get_pixel(x, y).a > 0.5:
				bottom = y
				break
		if bottom >= 0:
			break
	if bottom < 0:
		return
	var arm := 3 if big else 2
	var fy := mini(bottom + arm, img.get_height() - 1 - arm)
	var glow := Color.from_hsv(accent_hue, 0.55, 1.0)
	var area := Rect2i(Vector2i.ZERO, img.get_size())
	# A plus sign two pixels thick on the middle line, white in the centre.
	for i in range(-arm, arm + 1):
		for dx in [-1, 0]:
			for p: Vector2i in [Vector2i(cx + dx + i, fy), Vector2i(cx + dx, fy + i)]:
				if area.has_point(p):
					img.set_pixel(p.x, p.y, Color.WHITE if absi(i) <= 0 else glow)
