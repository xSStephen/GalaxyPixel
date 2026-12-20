shader_type canvas_item;
render_mode blend_mix;
// Living planet: an organic surface of folds, veins that pulse with light and
// glowing pores. It turns slowly and breathes once per loop (time 0 -> 2*PI
// with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.4;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.58;
uniform float vein_width : hint_range(0.02, 0.4) = 0.12;
uniform float warp : hint_range(0.0, 2.0) = 0.8;
uniform float pores : hint_range(0.0, 1.0) = 0.3;
// 0-2: flesh light -> dark, 3-4: veins (glowing, dim), 5: pores, 6: deep shadow
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float a = step(length(uv - vec2(0.5)), 0.49999);
	float d = distance(uv, light_origin);
	float t = time * time_speed;
	// The surface turns by two noise tiles per loop.
	vec2 s = rotate(spherify(uv), rotation) * size + vec2(t / 3.14159 * size, 0.0);

	// Folds: noise warped by noise, used for shading and to bend the cells.
	vec2 q = vec2(fbm(s), fbm(s + vec2(5.2, 1.3)));
	float breath = 0.5 + 0.5 * sin(t);
	float shade = d + (q.x - 0.5) * 0.25;
	vec4 col = colors[0];
	if (shade > light_border_1 || (shade > light_border_1 - 0.03 && !dith)) {
		col = colors[1];
	}
	if (shade > light_border_2) {
		col = colors[2];
	}
	if (shade > light_border_2 + 0.12 && dith) {
		col = colors[6];
	}

	// Cells: two per noise tile (so they wrap with the turning surface), bent by
	// the folds. Veins run along the cell walls, pores sit in the cell middles.
	vec2 g = s * 2.0 + (q - 0.5) * warp * 2.0;
	vec2 base = floor(g);
	float f1 = 9.0;
	float f2 = 9.0;
	vec2 near_cell = base;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 jitter = vec2(rand(c * 0.5), rand(c * 0.5 + vec2(0.25, 0.75)));
			float dist = distance(g, c + 0.5 + (jitter - 0.5) * 0.8);
			if (dist < f1) {
				f2 = f1;
				f1 = dist;
				near_cell = c;
			} else if (dist < f2) {
				f2 = dist;
			}
		}
	}
	if (f2 - f1 < vein_width) {
		// Veins glow in a wave that travels across the planet once per loop.
		float wave = 0.5 + 0.5 * sin(t + s.x * 3.14159 / size);
		col = (wave * (0.6 + 0.4 * breath) > 0.45 && f2 - f1 < vein_width * 0.55) ? colors[3] : colors[4];
	}
	// Pores open and close, each on its own beat.
	float h = rand(near_cell * 0.5 + vec2(0.5, 0.0));
	float beat = 0.5 + 0.5 * sin(t + h * 6.28318);
	if (h < pores && f1 < 0.08 + 0.1 * beat) {
		col = f1 < 0.07 ? colors[5] : colors[4];
	}
	COLOR = vec4(col.rgb, a * col.a);
}
