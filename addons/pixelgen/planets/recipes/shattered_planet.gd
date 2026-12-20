@tool
extends PixelGenPaletteRecipe
## Colour recipe for Shattered planet: rock light -> dark, hot cracks, glowing core.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 1.0)
	var heat := rng.range_f(-0.05, 0.12) if rng.next_u32() % 3 else rng.range_f(0.45, 0.6)
	var cols := PackedColorArray()
	for i in 3:
		cols.append(Color.from_hsv(rock, 0.18 + i * 0.07, 0.72 - i * 0.24))
	cols.append(Color.from_hsv(fposmod(heat + 0.06, 1.0), 0.55, 1.0))
	cols.append(Color.from_hsv(fposmod(heat, 1.0), 0.85, 0.75))
	cols.append(Color.from_hsv(fposmod(heat + 0.1, 1.0), 0.2, 1.0))
	cols.append(Color.from_hsv(fposmod(heat + 0.03, 1.0), 0.7, 0.95))
	return cols
