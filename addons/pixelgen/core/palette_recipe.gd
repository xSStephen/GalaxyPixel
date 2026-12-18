@tool
class_name PixelGenPaletteRecipe
extends RefCounted
## Makes a random palette for one generator, in that generator's colour order.
## Like PixelPlanets, recipes use Godot's global random generator for now.


func generate() -> PackedColorArray:
	return PackedColorArray()


## Cosine palette, after https://iquilezles.org/articles/palettes/
## (PixelPlanets' _generate_new_colorscheme, unchanged).
static func cosine_scheme(n_colors: int, hue_diff := 0.9, saturation := 0.5) -> PackedColorArray:
	var a := Vector3(0.5, 0.5, 0.5)
	var b := Vector3(0.5, 0.5, 0.5) * saturation
	var c := Vector3(randf_range(0.5, 1.5), randf_range(0.5, 1.5), randf_range(0.5, 1.5)) * hue_diff
	var d := Vector3(randf_range(0.0, 1.0), randf_range(0.0, 1.0), randf_range(0.0, 1.0)) * randf_range(1.0, 3.0)

	var cols := PackedColorArray()
	var n := float(n_colors - 1.0)
	n = max(1, n)
	for i in range(0, n_colors, 1):
		var vec3 := Vector3()
		vec3.x = (a.x + b.x * cos(6.28318 * (c.x * float(i / n) + d.x)))
		vec3.y = (a.y + b.y * cos(6.28318 * (c.y * float(i / n) + d.y)))
		vec3.z = (a.z + b.z * cos(6.28318 * (c.z * float(i / n) + d.z)))
		cols.append(Color(vec3.x, vec3.y, vec3.z))
	return cols
