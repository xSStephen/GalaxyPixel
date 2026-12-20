@tool
extends PixelGenPaletteRecipe
## Colour recipe for Alien flora: vegetation in purples, teals or magentas, odd-coloured seas.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var plant := rng.range_f(0.72, 0.95) if rng.next_u32() % 2 else rng.range_f(0.42, 0.5)
	var sea := fposmod(plant + rng.range_f(0.3, 0.5), 1.0)
	var cols := PackedColorArray()
	for i in 4:
		cols.append(Color.from_hsv(fposmod(plant + i * 0.02, 1.0), 0.5 + i * 0.08, 0.85 - i * 0.18))
	cols.append(Color.from_hsv(sea, 0.55, 0.7))
	cols.append(Color.from_hsv(fposmod(sea + 0.03, 1.0), 0.6, 0.42))
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(plant, 0.06 + t * 0.15, 0.98 - t * 0.42))
	return cols
