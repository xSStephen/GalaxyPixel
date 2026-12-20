shader_type canvas_item;
render_mode blend_mix;
// Rubble pile: a loose cluster of boulders held together by their own weak
// gravity, circling each other and passing in front of and behind one another,
// in a haze of dust. One circuit per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 600) = 120.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.2;
uniform float boulders : hint_range(4.0, 16.0, 1.0) = 10.0;
uniform float spread : hint_range(0.1, 0.4) = 0.24;
uniform float boulder_size : hint_range(0.06, 0.2) = 0.13;
uniform float dust : hint_range(0.0, 1.0) = 0.4;
// 0-2: rock light -> dark, 3: dust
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
	vec2 p = (uv - 0.5) * planet_scale;
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec4 col = vec4(0.0);

	// Dust haze round the cluster, drifting on a circle so it comes back.
	vec2 sway = vec2(cos(t), sin(t)) * 0.05;
	float haze = fbm(p * size + sway * size) * (1.0 - smoothstep(0.15, 0.48, length(p)));
	if (haze > 0.45 - dust * 0.2 && dith) {
		col = colors[3];
		col.a = 0.6;
	}
	float best_z = -9.0;
	for (int j = 0; j < 16; j++) {
		float fj = float(j);
		if (fj >= floor(boulders)) {
			break;
		}
		// Each boulder circles the centre on its own tilted orbit, once per loop.
		float a = hash(fj + 1.0) * TAU + t * (hash(fj + 2.0) > 0.4 ? 1.0 : -1.0);
		float orbit = spread * (0.3 + hash(fj + 3.0) * 0.7);
		float tilt = (hash(fj + 4.0) - 0.5) * 2.4 + rotation;
		vec3 pos = vec3(cos(a) * orbit, 0.0, sin(a) * orbit);
		pos = vec3(pos.x, pos.z * sin(tilt), pos.z * cos(tilt));
		vec2 local = p - pos.xy;
		float rad = boulder_size * (0.5 + hash(fj + 5.0) * 0.7);
		// Lumpy outline that tumbles as it goes round.
		float la = atan(local.y, local.x) + a * (hash(fj + 6.0) > 0.5 ? 1.0 : -1.0);
		float lump = 0.82 + 0.14 * sin(la * 3.0 + fj * 1.7) + 0.08 * sin(la * 5.0 + fj);
		float d = length(local) / (rad * lump);
		if (d < 1.0 && pos.z > best_z) {
			best_z = pos.z;
			float lit = dot(normalize(local + vec2(0.0001)), light) * d + (pos.z / max(spread, 0.01)) * 0.15;
			col = lit > 0.3 ? colors[0] : (lit > -0.25 || (lit > -0.45 && dith) ? colors[1] : colors[2]);
		}
	}
	COLOR = col;
}
