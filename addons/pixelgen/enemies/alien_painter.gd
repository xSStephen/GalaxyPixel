@tool
class_name PixelGenAlienPainter
extends RefCounted
## The painting pipeline for procedural enemies (spike A0, see
## docs/enemy-generator-plan.md). Body plans (alien_plans.gd) place parts; the
## painter keeps per-pixel buffers (material, part, height, normal, glow) and
## turns them into a pixel-art sprite in Arkerion's style:
##   one-sided light from the upper left, colour ramps (no blending, no
##   half-transparent pixels), dark seams where parts meet, engraved grooves,
##   cast shadows from raised parts, glowing cores and a dark outline.
## Plain float math on the CPU: the same calls always give the same pixels.

const NONE := 0
const METAL := 1
## Darker, recessed metal (vents, sockets, armour joints).
const ARMOUR := 2
## Painted accent colour (trims, stripes).
const ACCENT := 3
## Glowing parts (cores, engines, lights). Shaded by distance to their centre.
const GLOW := 4
## Canopies and eyes.
const GLASS := 5
## Glowing parts in the second accent colour (small lights).
const GLOW2 := 6
## Painted or organic parts in the second accent colour (tentacles, crystals).
const ACCENT2 := 7

## Light from the upper left, like Arkerion's art.
const LIGHT := Vector3(-0.55, -0.62, 0.56)
const EMPTY_Z := -1000.0

var size: int
var mat: PackedInt32Array
var part: PackedInt32Array
var height: PackedFloat32Array
var normal: PackedVector3Array
var glow: PackedFloat32Array
## Ramp steps added by detail passes (grooves, highlights).
var shift: PackedInt32Array
## Weapon muzzles (pixel positions, left half and centre): the firing frame
## flashes here. Engine exhausts: the firing frame flares here.
var muzzles: Array[Vector2] = []
var exhausts: Array[Vector2] = []
var _parts := 0


func _init(canvas := 64) -> void:
	size = canvas
	var n := size * size
	mat.resize(n)
	part.resize(n)
	height.resize(n)
	height.fill(EMPTY_Z)
	normal.resize(n)
	glow.resize(n)
	shift.resize(n)


func new_part() -> int:
	_parts += 1
	return _parts


func filled(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < size and y < size and mat[y * size + x] != NONE


func _put(x: int, y: int, z: float, n: Vector3, m: int, id: int, g := 0.0) -> void:
	if x < 0 or y < 0 or x >= size or y >= size:
		return
	var i := y * size + x
	if z <= height[i]:
		return
	height[i] = z
	normal[i] = n
	mat[i] = m
	part[i] = id
	glow[i] = g
	shift[i] = 0


# --- parts ----------------------------------------------------------------------

## A body of revolution along the vertical axis at `cx`, from y0 (top, the back)
## to y1 (bottom, the nose). `profile` holds half-widths at evenly spaced points.
## `flat` (0..1) flattens the cross-section towards a plate.
func lathe(cx: float, y0: float, y1: float, profile: PackedFloat32Array, base_z: float,
		depth: float, m := METAL, flat := 0.0, facets := 0) -> int:
	var id := new_part()
	var length := y1 - y0
	for py in range(floori(y0), ceili(y1) + 1):
		var t := (py + 0.5 - y0) / length
		if t < 0.0 or t > 1.0:
			continue
		var w := _profile(profile, t)
		if w < 0.5:
			continue
		var dw := (_profile(profile, t + 0.03) - _profile(profile, t - 0.03)) / (0.06 * length)
		for px in range(floori(cx - w), ceili(cx + w) + 1):
			var u := (px + 0.5 - cx) / w
			if absf(u) > 1.0:
				continue
			if facets > 0:
				# Hard facets instead of a round cross-section (an armoured, angular hull).
				u = clampf(roundf(u * facets) / facets, -0.92, 0.92)
			var nz := sqrt(1.0 - u * u)
			var n := Vector3(u, -clampf(dw, -1.5, 1.5) * nz, nz).lerp(Vector3(0, 0, 1), flat).normalized()
			_put(px, py, base_z + depth * nz, n, m, id)
	return id


## A dome (ellipsoid seen from above). Glow parts get 1 at the centre, 0 at the rim.
func ellipse(cx: float, cy: float, rx: float, ry: float, base_z: float, depth: float,
		m := METAL, flat := 0.0) -> int:
	var id := new_part()
	for py in range(floori(cy - ry), ceili(cy + ry) + 1):
		for px in range(floori(cx - rx), ceili(cx + rx) + 1):
			var u := (px + 0.5 - cx) / rx
			var v := (py + 0.5 - cy) / ry
			var d2 := u * u + v * v
			if d2 > 1.0:
				continue
			var nz := sqrt(1.0 - d2)
			var n := Vector3(u, v, nz).lerp(Vector3(0, 0, 1), flat).normalized()
			_put(px, py, base_z + depth * nz, n, m, id, 1.0 - sqrt(d2))
	return id


## A flat plate (wing, fin, armour panel) with bevelled edges `bevel` px wide.
## `tilt` leans the whole plate (x > 0: faces right, y > 0: faces down).
func plate(pts: PackedVector2Array, base_z: float, bevel: float, m := METAL,
		tilt := Vector2.ZERO) -> int:
	var id := new_part()
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	for py in range(floori(r.position.y), ceili(r.end.y) + 1):
		for px in range(floori(r.position.x), ceili(r.end.x) + 1):
			var c := Vector2(px + 0.5, py + 0.5)
			if not Geometry2D.is_point_in_polygon(c, pts):
				continue
			var best := INF
			var out := Vector2.ZERO
			for k in pts.size():
				var q := Geometry2D.get_closest_point_to_segment(c, pts[k], pts[(k + 1) % pts.size()])
				var d := c.distance_to(q)
				if d < best:
					best = d
					out = q - c
			var e := clampf(1.0 - best / bevel, 0.0, 1.0)
			var o := out.normalized() if out.length() > 0.001 else Vector2.ZERO
			var n := Vector3(o.x * e * 0.9 + tilt.x, o.y * e * 0.9 + tilt.y, 1.0).normalized()
			_put(px, py, base_z - e * 0.4, n, m, id)
	return id


## A ring (torus seen from above) around (cx, cy): radius `r`, tube `thick` px.
func ring(cx: float, cy: float, r: float, thick: float, base_z: float, m := METAL) -> int:
	var id := new_part()
	var outer := r + thick * 0.5
	for py in range(floori(cy - outer), ceili(cy + outer) + 1):
		for px in range(floori(cx - outer), ceili(cx + outer) + 1):
			var d := Vector2(px + 0.5 - cx, py + 0.5 - cy)
			var u := (d.length() - r) / (thick * 0.5)
			if absf(u) > 1.0:
				continue
			var radial := d.normalized() if d.length() > 0.001 else Vector2.ZERO
			var nz := sqrt(1.0 - u * u)
			_put(px, py, base_z + nz, Vector3(radial.x * u, radial.y * u, nz).normalized(), m, id)
	return id


## A tapering chain of domes along `pts` (tentacles, feelers). One part, so
## the chain shades as one piece; the last dome can glow.
func tentacle(pts: PackedVector2Array, w0: float, w1: float, base_z: float, m := ACCENT2, glow_tip := false) -> int:
	var id := new_part()
	var total := 0.0
	for k in pts.size() - 1:
		total += pts[k].distance_to(pts[k + 1])
	var walked := 0.0
	for k in pts.size() - 1:
		var seg := pts[k].distance_to(pts[k + 1])
		var steps := maxi(1, ceili(seg * 1.5))
		for t in steps:
			var c := pts[k].lerp(pts[k + 1], float(t) / steps)
			var f := (walked + seg * float(t) / steps) / maxf(total, 0.001)
			var r := lerpf(w0, w1, f)
			for py in range(floori(c.y - r), ceili(c.y + r) + 1):
				for px in range(floori(c.x - r), ceili(c.x + r) + 1):
					var d := Vector2(px + 0.5 - c.x, py + 0.5 - c.y) / r
					var d2 := d.length_squared()
					if d2 > 1.0:
						continue
					var nz := sqrt(1.0 - d2)
					_put(px, py, base_z + nz * r * 0.4, Vector3(d.x, d.y, nz).normalized(), m, id)
		walked += seg
	if glow_tip:
		var e := pts[pts.size() - 1]
		ellipse(e.x, e.y, maxf(w1, 1.0) + 0.4, maxf(w1, 1.0) + 0.4, base_z + 1.0, 0.3, GLOW2)
	return id


## A thin line part (antenna, strut, prong) of width ~1-2 px.
func strut(a: Vector2, b: Vector2, width: float, base_z: float, m := METAL) -> int:
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x) * width * 0.5
	return plate(PackedVector2Array([a - side, b - side, b + side, a + side]), base_z, width, m)


# --- detail passes ----------------------------------------------------------------

## Repaints filled pixels of `id` (or of any part when -1) inside the rect.
func paint_rect(r: Rect2i, m: int, id := -1) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if filled(x, y) and (id < 0 or part[y * size + x] == id):
				mat[y * size + x] = m


## Paints pixels of part `id` that lie within `width` px of the segment a-b.
func paint_edge(id: int, a: Vector2, b: Vector2, width: float, m: int) -> void:
	for y in size:
		for x in size:
			var i := y * size + x
			if part[i] != id:
				continue
			var c := Vector2(x + 0.5, y + 0.5)
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= width:
				mat[i] = m


## An engraved horizontal line on part `id`: a dark row with a lit row under it.
## Only where the part is at least 2 px from its own edge, so outlines stay clean.
func groove_row(y: int, id: int) -> void:
	for x in size:
		if _inner(x, y, id) and _inner(x, y + 1, id):
			shift[y * size + x] -= 2
			shift[(y + 1) * size + x] += 1


## A line on part `id` from a to b (pixels whose 4 neighbours are all filled).
## mode &"groove": engraved (dark, lit pixel below); &"trace": a glowing circuit
## line in the accent colour; &"ridge": a raised highlight.
func line(id: int, a: Vector2, b: Vector2, mode := &"groove") -> void:
	var steps := maxi(1, ceili(a.distance_to(b) * 2.0))
	var done := {}
	for k in steps + 1:
		var c := a.lerp(b, float(k) / steps)
		var q := Vector2i(floori(c.x), floori(c.y))
		if done.has(q) or not _surrounded(q.x, q.y) or part[q.y * size + q.x] != id:
			continue
		done[q] = true
		var i := q.y * size + q.x
		match mode:
			&"trace":
				mat[i] = GLOW
				glow[i] = 0.45
			&"ridge":
				shift[i] += 2
			_:
				shift[i] -= 2
				if filled(q.x, q.y + 1) and part[i + size] == id and not done.has(q + Vector2i(0, 1)):
					shift[i + size] += 1


func _surrounded(x: int, y: int) -> bool:
	return filled(x, y) and filled(x + 1, y) and filled(x - 1, y) and filled(x, y + 1) and filled(x, y - 1)


## A glowing circuit line along `path` (pixel corners, mirrored to the other
## side) on any part in `parts` (id -> true). Each end gets a brighter node.
func circuit(path: Array, parts: Dictionary) -> void:
	for side in 2:
		var pts := []
		for q in path:
			var v: Vector2i = q
			pts.append(v if side == 0 else Vector2i(size - 1 - v.x, v.y))
		for k in pts.size() - 1:
			var a: Vector2i = pts[k]
			var b: Vector2i = pts[k + 1]
			var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
			for t in n + 1:
				var c := Vector2i(roundi(lerpf(a.x, b.x, float(t) / maxi(n, 1))), roundi(lerpf(a.y, b.y, float(t) / maxi(n, 1))))
				_trace_pixel(c, parts, 0.45)
		for end in [pts[0], pts[pts.size() - 1]]:
			var e: Vector2i = end
			_trace_pixel(e, parts, 0.85)
			_trace_pixel(e + Vector2i(1, 0), parts, 0.6)
			_trace_pixel(e + Vector2i(0, 1), parts, 0.6)


func _trace_pixel(c: Vector2i, parts: Dictionary, g: float) -> void:
	if not _surrounded(c.x, c.y):
		return
	var i := c.y * size + c.x
	if not parts.has(part[i]) or mat[i] == GLASS:
		return
	if mat[i] != GLOW or glow[i] < g:
		mat[i] = GLOW
		glow[i] = g


## Bright single-pixel studs (rivets, sensor lights) on part `id`, mirrored.
func studs(id: int, points: Array, mode := &"ridge") -> void:
	for c in points:
		for q in [Vector2i(floori(c.x), floori(c.y)), Vector2i(size - 1 - floori(c.x), floori(c.y))]:
			if _surrounded(q.x, q.y) and part[q.y * size + q.x] == id:
				var i: int = q.y * size + q.x
				if mode == &"trace":
					mat[i] = GLOW
					glow[i] = 0.7
				else:
					shift[i] += 3


## Same, vertical (a seam down the spine).
func groove_col(x: int, id: int, y0: int, y1: int) -> void:
	for y in range(y0, y1):
		if _inner(x, y, id):
			shift[y * size + x] -= 2


func _inner(x: int, y: int, id: int) -> bool:
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = Vector2i(x, y) + d
		if not filled(q.x, q.y) or part[q.y * size + q.x] != id:
			return false
	return true


## The firing frame (Arkerion shows it for 0.3 s when an enemy fires or dives):
## a flash at every muzzle, a longer flame at every exhaust. Call before render()
## with glow_boost > 0. Shapes only grow by the flashes.
func add_flashes() -> void:
	var k := size / 64.0
	for m in muzzles:
		for c in [m, Vector2(size - m.x, m.y)]:
			ellipse(c.x, c.y + 1.5 * k, 1.8 * k, 2.6 * k, 6.0, 0.3, GLOW)
			strut(c, c + Vector2(0, 4.5 * k), 1.2 * k, 6.5, GLOW)
	for e in exhausts:
		for c in [e, Vector2(size - e.x, e.y)]:
			ellipse(c.x, c.y - 2.0 * k, 1.6 * k, 3.2 * k, 5.0, 0.3, GLOW)


## Tiled armour: splits the parts in `parts` (id -> true) into irregular
## plates about `cell` px across (a mirrored Voronoi pattern from seed `s`).
## Plate edges are engraved; each plate gets its own tone (-1..+1 ramp steps).
func tile_cells(parts: Dictionary, cell: float, s: PixelGenSeedStream) -> void:
	var half := size / 2
	var cols := ceili(half / cell) + 1
	var rows := ceili(size / cell) + 1
	var seeds := {}
	for gy in rows:
		for gx in cols:
			seeds[Vector2i(gx, gy)] = Vector2((gx + s.range_f(0.15, 0.85)) * cell, (gy + s.range_f(0.15, 0.85)) * cell)
	var tones := {}
	for key in seeds:
		tones[key] = [-1, 0, 0, 1][s.range_i(0, 3)]
	for y in size:
		for x in size:
			var i := y * size + x
			if not parts.has(part[i]) or mat[i] == NONE or not _surrounded(x, y):
				continue
			# Work in left-half coordinates so the pattern mirrors exactly.
			var lx := x if x < half else size - 1 - x
			var c := Vector2(half - 0.5 - lx, y + 0.5)
			var g := Vector2i(floori(c.x / cell), floori(c.y / cell))
			var d1 := INF
			var d2 := INF
			var best := Vector2i.ZERO
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var key := g + Vector2i(ox, oy)
					if not seeds.has(key):
						continue
					var d: float = c.distance_to(seeds[key])
					if d < d1:
						d2 = d1
						d1 = d
						best = key
					elif d < d2:
						d2 = d
			if d2 - d1 < 1.1:
				shift[i] -= 2
			else:
				shift[i] += tones[best]


## An inlaid channel on part `id`: the pixels inside a vertical profile (as in
## lathe()) become a recessed strip of `fill` plates, framed by a `trim` rim.
## Some plates glow. Used for elites' core channels.
func inlay(id: int, cx: float, y0: float, y1: float, profile: PackedFloat32Array, fill: int, trim: int,
		cell: float, s: PixelGenSeedStream) -> void:
	var length := y1 - y0
	var members := {}
	for y in size:
		var t := (y + 0.5 - y0) / length
		if t < 0.0 or t > 1.0:
			continue
		var w := _profile(profile, t)
		if w < 1.0:
			continue
		for x in size:
			var i := y * size + x
			if part[i] != id or mat[i] == NONE:
				continue
			var u := (x + 0.5 - cx) / w
			if absf(u) > 1.0:
				continue
			var edge := w * (1.0 - absf(u)) < 1.6 or t * length < 1.6 or (1.0 - t) * length < 1.6
			if edge:
				mat[i] = trim
				shift[i] = 1
			else:
				mat[i] = fill
				normal[i] = Vector3(-u * 0.7, -0.2, 1.0).normalized()
				shift[i] = 0
				members[i] = true
	# Plates inside the channel: engraved edges, some glowing.
	var tmp_part := new_part()
	var saved := {}
	for i in members:
		saved[i] = part[i]
		part[i] = tmp_part
	tile_cells({tmp_part: true}, cell, s)
	for i in members:
		part[i] = saved[i]
		if shift[i] >= 1:
			mat[i] = GLOW2
			glow[i] = 0.35


## A circular engraved line (or trace) on part `id`.
func circle_line(id: int, cx: float, cy: float, r: float, mode := &"groove") -> void:
	var n := maxi(12, ceili(r * 3.0))
	for j in n:
		var a := TAU * j / n
		var b := TAU * (j + 1) / n
		line(id, Vector2(cx + cos(a) * r, cy + sin(a) * r), Vector2(cx + cos(b) * r, cy + sin(b) * r), mode)


## Makes the silhouette exactly mirror-symmetric: a pixel filled on one side
## only (rounding at part edges) is copied to the other side, normal mirrored.
func symmetrize() -> void:
	for y in size:
		for x in size / 2:
			var i := y * size + x
			var j := y * size + size - 1 - x
			if (mat[i] == NONE) == (mat[j] == NONE):
				continue
			var from := i if mat[i] != NONE else j
			var to := j if from == i else i
			mat[to] = mat[from]
			part[to] = part[from]
			height[to] = height[from]
			normal[to] = Vector3(-normal[from].x, normal[from].y, normal[from].z)
			glow[to] = glow[from]
			shift[to] = shift[from]


## Removes stray pixels (at most one filled side neighbour).
func prune() -> void:
	for _pass in 2:
		var drop := PackedInt32Array()
		for y in size:
			for x in size:
				if not filled(x, y):
					continue
				var c := int(filled(x + 1, y)) + int(filled(x - 1, y)) + int(filled(x, y + 1)) + int(filled(x, y - 1))
				if c <= 1:
					drop.append(y * size + x)
		for i in drop:
			mat[i] = NONE
			height[i] = EMPTY_Z


## Opaque-pixel bounds of a finished sprite (Arkerion's mini-boss hitbox).
static func opaque_rect(img: Image) -> Rect2i:
	var used := img.get_used_rect()
	return used


## Filled-pixel bounding box.
func bounds() -> Rect2i:
	var lo := Vector2i(size, size)
	var hi := Vector2i(-1, -1)
	for y in size:
		for x in size:
			if filled(x, y):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE) if hi.x >= 0 else Rect2i()


# --- render -------------------------------------------------------------------------

## The sprite. `pal` comes from palette().
## `glow_boost` brightens every glowing pixel (the firing frame).
func render(pal: Dictionary, glow_boost := 0.0) -> Image:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var light := LIGHT.normalized()
	var metal: PackedColorArray = pal.metal
	var accent: PackedColorArray = pal.accent
	var glow_ramp: PackedColorArray = pal.glow
	var glass: PackedColorArray = pal.glass
	var glow2: PackedColorArray = pal.glow2
	var accent2: PackedColorArray = pal.accent2
	for y in size:
		for x in size:
			var i := y * size + x
			var m := mat[i]
			if m == NONE:
				continue
			var lit := normal[i].dot(light)
			# Flat plates sit in the middle of the ramp; only edges facing the light get bright.
			# Steep curve: flat plates are dark gunmetal, edges facing the light pop.
			var level := clampf(0.95 * lit + 0.0, 0.0, 1.0)
			# Specular: surfaces turned towards the light get an extra bright step.
			if lit > 0.8:
				level += 0.15
			# Cast shadow from raised parts towards the upper left.
			for k in range(1, 4):
				if filled(x - k, y - k) and height[(y - k) * size + x - k] > height[i] + 0.45 * k:
					level *= 0.6
					break
			# Seam: where parts meet, the lower one gets a dark line (black next to a raised part).
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if filled(q.x, q.y):
					var j := q.y * size + q.x
					if part[j] != part[i] and height[j] > height[i]:
						level -= 0.5 if height[j] > height[i] + 0.3 else 0.25
						break
			# Rim: pixels on the silhouette edge get darker, most on the shadow side.
			if not (filled(x + 1, y) and filled(x, y + 1)):
				level -= 0.25
			elif not (filled(x - 1, y) and filled(x, y - 1)):
				level -= 0.08
			level = clampf(level, 0.0, 1.0)
			var c: Color
			match m:
				METAL:
					c = metal[clampi(roundi(level * (metal.size() - 1)) + shift[i], 0, metal.size() - 1)]
				ARMOUR:
					c = metal[clampi(roundi(level * (metal.size() - 4)) + shift[i], 0, metal.size() - 1)]
				ACCENT:
					c = accent[clampi(roundi(level * (accent.size() - 1)) + shift[i], 0, accent.size() - 1)]
				GLOW:
					var g := clampf(glow[i] * 1.5 + (level - 0.5) * 0.3 + glow_boost, 0.0, 1.0)
					c = glow_ramp[clampi(roundi(g * (glow_ramp.size() - 1)), 0, glow_ramp.size() - 1)]
				ACCENT2:
					c = accent2[clampi(roundi(level * (accent2.size() - 1)) + shift[i], 0, accent2.size() - 1)]
				GLOW2:
					var g2 := clampf(glow[i] * 1.5 + (level - 0.5) * 0.3 + glow_boost, 0.0, 1.0)
					c = glow2[clampi(roundi(g2 * (glow2.size() - 1)), 0, glow2.size() - 1)]
				GLASS:
					var gi := roundi(level * (glass.size() - 2))
					if lit > 0.93:
						gi = glass.size() - 1
					c = glass[clampi(gi + shift[i], 0, glass.size() - 1)]
			img.set_pixel(x, y, c)
	# Dark outline around the silhouette.
	var outline: Color = pal.outline
	for y in size:
		for x in size:
			if not filled(x, y) and (filled(x + 1, y) or filled(x - 1, y) or filled(x, y + 1) or filled(x, y - 1)):
				img.set_pixel(x, y, outline)
	return img


## Colour ramps for one enemy: cool metal greys plus one accent family.
## `accent2_hue` < 0: the second accent is the first one.
## `steps` = metal ramp length (more for 128 px sprites).
static func palette(accent_hue: float, metal_hue := 0.6, metal_sat := 0.14, accent2_hue := -1.0, steps := 9) -> Dictionary:
	var metal := PackedColorArray()
	for i in steps:
		var t := i / float(steps - 1)
		metal.append(Color.from_hsv(fposmod(metal_hue + 0.05 * (0.5 - t), 1.0),
			clampf(metal_sat * (1.4 - 0.9 * t), 0.0, 1.0), 0.06 + 0.84 * pow(t, 1.3)))
	var accent := _accent_ramp(accent_hue)
	var accent2 := _accent_ramp(accent2_hue) if accent2_hue >= 0.0 else accent
	var glow_ramp := _glow_ramp(accent_hue)
	var glow2 := _glow_ramp(accent2_hue) if accent2_hue >= 0.0 else glow_ramp
	var glass := PackedColorArray()
	for i in 5:
		var t := i / 4.0
		glass.append(Color.from_hsv(fposmod(accent_hue + 0.04, 1.0), 0.75 - 0.5 * t, 0.16 + 0.8 * t))
	return {
		"metal": metal, "accent": accent, "glow": glow_ramp, "glow2": glow2, "accent2": accent2, "glass": glass,
		"outline": Color.from_hsv(fposmod(metal_hue + 0.03, 1.0), 0.5, 0.035),
	}


static func _accent_ramp(hue: float) -> PackedColorArray:
	var out := PackedColorArray()
	for i in 7:
		var t := i / 6.0
		out.append(Color.from_hsv(fposmod(hue + 0.04 * (0.5 - t), 1.0), 0.9 - 0.35 * t, 0.16 + 0.84 * t))
	return out


static func _glow_ramp(hue: float) -> PackedColorArray:
	var out := PackedColorArray()
	for i in 6:
		var t := i / 5.0
		out.append(Color.from_hsv(fposmod(hue + 0.02 * (0.5 - t), 1.0),
			clampf(0.95 - 0.85 * pow(t, 1.6), 0.0, 1.0), minf(1.0, 0.45 + 0.75 * t)))
	return out


static func _profile(profile: PackedFloat32Array, t: float) -> float:
	var f := clampf(t, 0.0, 1.0) * (profile.size() - 1)
	var i := mini(floori(f), profile.size() - 2)
	return lerpf(profile[i], profile[i + 1], f - i)
