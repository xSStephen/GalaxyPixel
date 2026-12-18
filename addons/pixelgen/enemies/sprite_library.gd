@tool
class_name PixelGenSpriteLibrary
extends RefCounted
## Base designs for the recolour generator, read from a folder laid out like
## Arkerion's assets/sprites/enemies:
##
##   regular_enemy/<name>_regular_enemy.png   64 px designs side by side (one per role)
##   elite_enemy/<name>_elite_enemy.png       128 px designs, side by side or stacked
##   mini_bosses.png                          128 px designs side by side
##
## The folder can be anywhere on disk (read with Image.load_from_file), or inside
## the project ("res://..."), where images are loaded as imported textures so it
## also works in an exported app.
## Design ids look like "regular/kepler/2", "elite/ember/0" or "mini_boss/7".

## Roster role of each regular-enemy column, as in Arkerion's PLANET_ROSTERS.
const ROLES: Array[StringName] = [&"grunt", &"spreader", &"tank", &"threat", &"spice"]

var root := ""
## id -> {"id", "kind", "group", "index", "role", "path", "rect": Rect2i}
var designs := {}
## Design ids in a fixed order (kind, then group, then index).
var ids: PackedStringArray = []

var _sheets := {}
var _accent_hue := {}


func _init(folder := "") -> void:
	if not folder.is_empty():
		scan(folder)


## Reads the folder. Returns the number of designs found.
func scan(folder: String) -> int:
	root = folder
	designs.clear()
	_sheets.clear()
	_accent_hue.clear()
	_in_project = folder.begins_with("res://")
	for f in _pngs(folder.path_join("regular_enemy")):
		var group := f.get_file().get_basename().trim_suffix("_regular_enemies").trim_suffix("_regular_enemy")
		_add_sheet(&"regular", group, folder.path_join("regular_enemy").path_join(f))
	for f in _pngs(folder.path_join("elite_enemy")):
		var group := f.get_file().get_basename().trim_suffix("_elite_enemy")
		_add_sheet(&"elite", group, folder.path_join("elite_enemy").path_join(f))
	if _exists(folder.path_join("mini_bosses.png")):
		_add_sheet(&"mini_boss", "", folder.path_join("mini_bosses.png"))
	ids = PackedStringArray(designs.keys())
	ids.sort()
	return ids.size()


func has(id: String) -> bool:
	return designs.has(id)


## Ids of one kind (&"regular", &"elite", &"mini_boss"), optionally of one role.
func ids_of(kind: StringName, role := &"") -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		var d: Dictionary = designs[id]
		if d.kind == kind and (role == &"" or d.role == role):
			out.append(id)
	return out


## The design's pixels (RGBA8). Sheets are loaded once and cached.
func image(id: String) -> Image:
	var d: Dictionary = designs[id]
	if not _sheets.has(d.path):
		_sheets[d.path] = _load(d.path)
	return (_sheets[d.path] as Image).get_region(d.rect)


func frame_size(id: String) -> Vector2i:
	return (designs[id].rect as Rect2i).size


## The design's own accent hue: the colour-wheel average of its saturated,
## bright pixels (glowing cores, engines, trims). Recolouring shifts from this.
func accent_hue(id: String) -> float:
	if not _accent_hue.has(id):
		_accent_hue[id] = PixelGenRecolor.accent_hue_of(image(id))
	return _accent_hue[id]


func _add_sheet(kind: StringName, group: String, path: String) -> void:
	var img := _load(path)
	if img == null:
		return
	_sheets[path] = img
	var w := img.get_width()
	var h := img.get_height()
	var size := 64 if kind == &"regular" else (h if w >= h else w)
	var horizontal := kind == &"regular" or w >= h
	var count := (w / size) if horizontal else (h / size)
	for i in count:
		var rect := Rect2i(i * size, 0, size, size) if horizontal else Rect2i(0, i * size, size, size)
		if img.get_region(rect).is_invisible():
			continue
		var id := "%s/%s/%d" % [kind, group, i] if not group.is_empty() else "%s/%d" % [kind, i]
		designs[id] = {
			"id": id, "kind": kind, "group": group, "index": i, "path": path, "rect": rect,
			"role": ROLES[i] if kind == &"regular" and i < ROLES.size() else &"",
		}


var _in_project := false


## Image as RGBA8, from disk or (for res:// paths) from the imported texture.
func _load(path: String) -> Image:
	var img: Image
	if _in_project:
		var tex := load(path) as Texture2D
		img = tex.get_image() if tex else null
	else:
		img = Image.load_from_file(path)
	if img:
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	return img


func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) if _in_project else FileAccess.file_exists(path)


func _pngs(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if _in_project:
		# list_directory() also sees images an export has converted.
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension().to_lower() == "png":
				out.append(f)
	elif DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f.get_extension().to_lower() == "png":
				out.append(f)
	out.sort()
	return out
