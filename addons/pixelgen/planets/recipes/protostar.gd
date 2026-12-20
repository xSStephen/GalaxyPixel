@tool
extends PixelGenPaletteRecipe
## Colour recipe for Protostar: glow, lobes, dust disk, rim, jets.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var lobe := rng.range_f(0.0, 1.0)
	var jet := rng.range_f(0.5, 0.65)
	return PackedColorArray([
		Color.from_hsv(0.12, 0.1, 1.0), Color.from_hsv(lobe, 0.45, 0.85), Color.from_hsv(lobe + 0.05, 0.6, 0.45),
		Color.from_hsv(lobe, 0.4, 0.08), Color.from_hsv(rng.range_f(0.05, 0.12), 0.5, 0.7),
		Color.from_hsv(jet, 0.3, 1.0),
	])
