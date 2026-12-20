shader_type canvas_item;
render_mode blend_mix;
// Comet: a small icy nucleus in a glowing coma, with a curved dust tail and a
// straight ion tail pointing away from the light. Drawn on a layer bigger than
// the body (planet_scale = layer size / body size). Loops when time goes
// 0 -> 2*PI with time_speed 1.

uniform float pixels : hint_range(10, 600) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float nucleus : hint_range(0.08, 0.3) = 0.17;
uniform float tail_length : hint_range(0.3, 1.0) = 0.85;
uniform float tail_width : hint_range(0.1, 0.6) = 0.32;
uniform float curve : hint_range(-1.0, 1.0) = 0.35;
// 0-2: nucleus light -> dark, 3: coma, 4: dust tail, 5: ion tail, 6: sparks
uniform vec4 colors[7] : source_color;
uniform float size = 8.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float rand(vec2 coord) {
	coord = mod(coord, vec2(2.0, 1.0) * round(size));
	return fract(sin(dot(coord, vec2(12.9898, 78.233))) * 15.5453 * seed);
}

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale + 0.5; // body space: the body's square is 0..1
	float t = time * time_speed;
	vec2 dir = normalize(vec2(0.5) - light_origin + vec2(0.0001));
	dir = (mat2(vec2(cos(rotation), -sin(rotation)), vec2(sin(rotation), cos(rotation))) * dir);
	// The nucleus sits towards the light so the whole comet is centred in the frame.
	vec2 v = p - vec2(0.5) + dir * tail_length * 0.4;
	vec2 perp = vec2(-dir.y, dir.x);
	float along = dot(v, dir);
	float across = dot(v, perp);
	vec4 col = vec4(0.0);

	// Tails: the dust tail bends, the ion tail is straight and thin.
	// Streaks move outward by two noise tiles per loop.
	float L = tail_length;
	if (along > 0.0 && along < L) {
		float k = along / L;
		float stream = fbm(vec2(along * size - t / 3.14159 * size, across * size * 3.0));
		float dust_off = across - curve * along * along;
		float dust_w = 0.06 + tail_width * k;
		float dust = (1.0 - k * 0.85) * (1.0 - abs(dust_off) / dust_w) + (stream - 0.5) * 0.5;
		if (abs(dust_off) < dust_w && (dust > 0.22 || (dust > 0.1 && dith))) {
			col = colors[4];
			col.a = dust > 0.5 ? 1.0 : 0.75;
		}
		float ion_w = 0.025 + 0.05 * k;
		float ion = (1.0 - k * 0.8) * (1.0 - abs(across) / ion_w) + (stream - 0.5) * 0.6;
		if (abs(across) < ion_w && ion > 0.25 && (ion > 0.45 || dith)) {
			col = colors[5];
		}
	}
	// Sparks fly down the tail, each once per loop.
	for (int j = 0; j < 8; j++) {
		float fj = float(j);
		float sp = fract(hash(fj) + t / 6.28318);
		vec2 pos = dir * sp * L + perp * ((hash(fj + 9.0) - 0.5) * tail_width * sp + curve * sp * sp * L * L);
		if (distance(v, pos) < 0.012 + 0.01 * (1.0 - sp)) {
			col = colors[6];
		}
	}
	// Coma: a soft glow around the nucleus.
	float r = length(v);
	if (r < nucleus * 1.9) {
		float g = 1.0 - (r - nucleus) / (nucleus * 0.9);
		if (g > 0.15 && dith && col.a < 0.5) {
			col = colors[3];
			col.a = g > 0.6 ? 0.9 : 0.5;
		}
	}
	// Nucleus: lumpy rock lit from the light.
	float lump = fbm(v * size + 4.0);
	if (r < nucleus * (0.85 + lump * 0.3)) {
		float lit = distance(v, -dir * nucleus * 0.8) / (nucleus * 2.0) + (lump - 0.5) * 0.4;
		col = lit < 0.45 ? colors[0] : (lit < 0.75 ? colors[1] : colors[2]);
	}
	COLOR = col;
}
