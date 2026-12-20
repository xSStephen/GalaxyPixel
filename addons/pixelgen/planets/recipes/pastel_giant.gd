@tool
extends PixelGenPaletteRecipe
## Colour recipe for Pastel giant: soft candy bands, light and dark sets.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var spread := rng.range_f(0.08, 0.2)
	var cols := PackedColorArray()
	for i in 3:
		cols.append(Color.from_hsv(fposmod(hue + i * spread, 1.0), 0.25 + i * 0.05, 0.98 - i * 0.08))
	for i in 3:
		cols.append(Color.from_hsv(fposmod(hue + i * spread + 0.05, 1.0), 0.35, 0.7 - i * 0.12))
	return cols
