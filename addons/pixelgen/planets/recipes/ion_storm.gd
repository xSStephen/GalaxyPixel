@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ion storm: cloud bright -> dark, lightning, flash glow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var cloud := rng.range_f(0.0, 1.0)
	var bolt := fposmod(cloud + rng.range_f(-0.1, 0.1), 1.0)
	return PackedColorArray([
		Color.from_hsv(cloud, 0.45, 0.8), Color.from_hsv(cloud + 0.03, 0.55, 0.52), Color.from_hsv(cloud + 0.06, 0.6, 0.3),
		Color.from_hsv(bolt, 0.1, 1.0), Color.from_hsv(bolt, 0.4, 0.95),
	])
