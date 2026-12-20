shader_type canvas_item;
render_mode blend_mix;
// Contact binary: a peanut-shaped asteroid, two lobes fused at a narrow neck,
// tumbling end over end once per loop (time 0 -> 2*PI with time_speed 1).
// The light stays put while the rock turns. Drawn on a layer a little bigger
// than the rock (planet_scale = layer / body).

uniform float pixels : hint_range(10, 600) = 120.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.2;
uniform float ratio : hint_range(0.5, 1.0) = 0.78;
uniform float neck : hint_range(0.0, 0.2) = 0.08;
uniform float lumpiness : hint_range(0.0, 0.25) = 0.12;
uniform float craters : hint_range(0.0, 1.0) = 0.4;
// 0-2: rock light -> dark, 3: crevice and crater floors
uniform vec4 colors[4] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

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
	vec2 world = (uv - 0.5) * planet_scale;
	float a = rotation + t; // one tumble per loop
	float ca = cos(a);
	float sa = sin(a);
	vec2 p = vec2(world.x * ca + world.y * sa, -world.x * sa + world.y * ca);
	// The two lobes, end to end, in the rock's own frame.
	float r_a = 0.28;
	float r_b = 0.28 * ratio;
	vec2 c_a = vec2(-r_b * 0.85, 0.0);
	vec2 c_b = vec2(r_a * 0.85, 0.02);
	float ang = atan(p.y, p.x);
	float lump = 1.0 + (fbm(vec2(ang / TAU * 2.0 * round(size), 1.5)) - 0.5) * lumpiness * 2.0;
	float da = length(p - c_a) / (r_a * lump);
	float db = length(p - c_b) / (r_b * lump);
	vec4 col = vec4(0.0);
	if (min(da, db) < 1.0) {
		// Shade with the nearer lobe's sphere, the light turned into the rock's frame.
		vec2 lw = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		vec2 lr = vec2(lw.x * ca + lw.y * sa, -lw.x * sa + lw.y * ca);
		vec2 local = da < db ? (p - c_a) / r_a : (p - c_b) / r_b;
		float z = sqrt(max(0.0, 1.0 - dot(local, local)));
		float bump = fbm(p * size * 1.5 + 2.0);
		float lit = dot(vec3(local, z), normalize(vec3(lr, 0.6))) + (bump - 0.5) * 0.5;
		col = lit > 0.4 ? colors[0] : (lit > -0.05 || (lit > -0.25 && dith) ? colors[1] : colors[2]);
		// The neck: a dark crevice where the lobes meet.
		if (abs(da - db) < neck && max(da, db) < 1.15) {
			col = colors[3];
		}
		// Craters fixed to the rock, so they tumble with it.
		vec2 cell = floor(p * 7.0);
		vec2 f = fract(p * 7.0) - 0.5;
		if (hash(dot(cell, vec2(5.0, 17.0))) < craters * 0.3 && length(f) < 0.3) {
			col = length(f) < 0.2 ? colors[3] : colors[2];
		}
	}
	COLOR = col;
}
