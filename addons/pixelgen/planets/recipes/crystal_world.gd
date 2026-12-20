@tool
extends PixelGenPaletteRecipe
## Colour recipe for Crystal world: four crystal shades, edge light, a second tint.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var cols := PackedColorArray()
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(hue + t * 0.08, 1.0), 0.35 + t * 0.4, 0.95 - t * 0.7))
	cols.append(Color.from_hsv(hue, 0.1, 1.0))
	cols.append(Color.from_hsv(fposmod(hue + rng.range_f(0.12, 0.3) * (1 if rng.next_u32() % 2 else -1), 1.0), 0.6, 0.8))
	return cols
