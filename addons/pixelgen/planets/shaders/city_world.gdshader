shader_type canvas_item;
render_mode blend_mix;
// City world: a planet covered by one city. City blocks and parks by day;
// on the night side the blocks light up. The lights turn with the city, so
// they stay put on it. One turn per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.42;
uniform float night : hint_range(0.0, 1.0) = 0.6;
uniform float blocks : hint_range(4.0, 40.0, 1.0) = 18.0;
uniform float parks : hint_range(0.0, 1.0) = 0.25;
uniform float lights : hint_range(0.0, 1.0) = 0.55;
// 0-2: city light -> dark, 3: roads, 4: parks, 5: night ground, 6-7: lights (warm, cool)
uniform vec4 colors[8] : source_color;
uniform float size = 4.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float rand(vec2 coord) {
	coord = mod(coord, vec2(2.0, 1.0) * round(size));
	return fract(sin(dot(coord, vec2(12.9898, 78.233))) * 15.5453 * seed);
}

float noise(vec2 coord) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);
	float a = rand(i);
	float b = rand(i + vec2(1.0, 0.0));
	float c = rand(i + vec2(0.0, 1.0));
	float d = rand(i + vec2(1.0, 1.0));
	vec2 cubic = f * f * (3.0 - 2.0 * f);
	return mix(a, b, cubic.x) + (c - a) * cubic.y * (1.0 - cubic.x) + (d - b) * cubic.x * cubic.y;
}

float fbm(vec2 coord) {
	float value = 0.0;
	float scale = 0.5;
	for (int i = 0; i < OCTAVES; i++) {
		value += noise(coord) * scale;
		coord *= 2.0;
		scale *= 0.5;
	}
	return value;
}

vec2 spherify(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	float z = sqrt(1.0 - dot(centered, centered));
	return centered / (z + 1.0) * 0.5 + 0.5;
}

vec2 rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}

// Hash of a whole block number, wrapped to one turn of the city (exact in floats).
float block_hash(vec2 cell, float per_tile, float salt) {
	cell.x = mod(cell.x, 2.0 * round(size) * per_tile);
	return fract(sin(dot(cell, vec2(12.9898, 78.233)) + salt) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float a = step(length(uv - vec2(0.5)), 0.49999);
	float d = distance(uv, light_origin);
	float t = time * time_speed;
	// Surface coordinates in noise tiles; the city turns two tiles per loop.
	vec2 s = rotate(spherify(uv), rotation) * size + vec2(t / PI * size, 0.0);
	// Blocks: a grid whose period divides the noise tile, so it wraps too.
	// Avenues run along every fourth row and column of blocks (4 divides one turn
	// of the city), and the grid bends with the land so it doesn't look ruled.
	float per_tile = max(1.0, floor(blocks / size));
	vec2 bend = vec2(fbm(s + vec2(0.0, 11.3)), fbm(s + vec2(0.0, 23.7))) - 0.5;
	vec2 g = s * per_tile + bend * per_tile * 0.6;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float h = block_hash(cell, per_tile, seed);
	float district = fbm(s + vec2(0.0, 0.37));
	vec2 ave = mod(cell, 4.0);
	bool road = (ave.x == 0.0 && f.x < 0.45) || (ave.y == 0.0 && f.y < 0.45);
	bool park = district < parks * 0.5 + 0.22;
	float edge = (1.0 / pixels) * dither_size;
	bool dark = d > light_border_1 + (h - 0.5) * 0.05;

	vec4 col;
	if (!dark || (d < light_border_1 + edge && dith)) {
		if (road) {
			col = colors[3];
		} else if (park) {
			col = colors[4];
		} else {
			float tall = h + (district - 0.5) * 0.6 + d * 0.8;
			col = tall < 0.55 ? colors[0] : (tall < 0.95 ? colors[1] : colors[2]);
		}
	} else {
		col = colors[5];
		// Lights: roads glow in strings, lit blocks show warm or cool windows.
		float far = smoothstep(light_border_1, light_border_1 + 0.25, d);
		float density = lights * far;
		if (road && !park && block_hash(cell, per_tile, seed + 17.0) < density * 1.2) {
			col = colors[6];
		} else if (!road && !park && h < density) {
			col = h < density * 0.6 ? colors[6] : colors[7];
		}
		if (d > light_border_1 + night && !(col == colors[6] || col == colors[7])) {
			col = colors[5];
		}
	}
	COLOR = vec4(col.rgb, a * col.a);
}
