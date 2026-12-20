shader_type canvas_item;
render_mode blend_mix;
// Evaporating giant: a gas giant so close to its star that its atmosphere boils
// off into a long tail pointing away from the light. The bands turn and the
// tail streams outward, once per loop (time 0 -> 2*PI with time_speed 1).
// Drawn on a layer bigger than the planet (planet_scale = layer / planet).

uniform float pixels : hint_range(10, 600) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float bands : hint_range(3.0, 16.0) = 8.0;
uniform float tail_length : hint_range(0.3, 1.0) = 0.8;
uniform float tail_width : hint_range(0.3, 1.0) = 0.6;
uniform float boil : hint_range(0.0, 1.0) = 0.5;
// 0-3: bands light -> dark, 4: lit glow, 5-6: tail (bright, dim)
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 away = normalize(vec2(0.5) - light_origin + vec2(0.0001));
	vec2 side = vec2(-away.y, away.x);
	// The planet sits towards the light so planet and tail fit the frame.
	vec2 centre = -away * 0.4;
	vec2 p = (uv - 0.5) * planet_scale - centre; // planet radius 0.5
	vec4 col = vec4(0.0);

	// The tail: widening, streaky, streaming outward (two noise tiles per loop).
	float along = dot(p, away);
	float across = dot(p, side);
	if (along > 0.0 && along < tail_length + 0.5) {
		float k = along / (tail_length + 0.5);
		float w = 0.45 + tail_width * k * 0.9;
		float streak = fbm(vec2(along * size - t / PI * size, across * size * 2.0));
		float v = (1.0 - k * 0.75) * (1.0 - abs(across) / w) * 1.15 + (streak - 0.5) * 0.5;
		if (abs(across) < w && (v > 0.35 || (v > 0.18 && dith))) {
			col = v > 0.5 ? colors[5] : colors[6];
			col.a = v > 0.5 ? 0.9 : 0.6;
		}
	}
	// The planet.
	float r2 = dot(p, p) * 4.0;
	if (r2 < 1.0) {
		float z = sqrt(1.0 - r2);
		vec2 q = p * 2.0;
		float c = cos(rotation);
		float s = sin(rotation);
		q = vec2(q.x * c - q.y * s, q.x * s + q.y * c);
		float lon = atan(q.x, z) + t;
		float lat = asin(clamp(q.y, -1.0, 1.0));
		float turb = fbm(vec2(lon / TAU * 2.0 * round(size), lat * size));
		float band = 0.5 + 0.5 * sin(lat * bands + turb * 4.0);
		vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		float lit = dot(vec3(p * 2.0, z), normalize(vec3(light, 0.6)));
		float shade = (1.0 - lit) * 0.6 + band * 0.5;
		int idx = int(clamp(floor(shade * 3.0), 0.0, 3.0));
		col = colors[idx];
		// The lit edge glows where the atmosphere boils off.
		if (lit > 0.3 && z < 0.4 + boil * 0.2 && (dith || z < 0.25)) {
			col = colors[4];
		}
	}
	COLOR = col;
}
