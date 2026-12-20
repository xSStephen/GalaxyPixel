shader_type canvas_item;
render_mode blend_mix;
// Planet collision: a smaller world smashing into a bigger one. Molten rock
// sprays from the impact and a fan of glowing debris is flung out, while both
// worlds turn. The debris streams out once per loop (time 0 -> 2*PI with
// time_speed 1). Drawn on a layer bigger than the big world (planet_scale).

uniform float pixels : hint_range(10, 900) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float ratio : hint_range(0.25, 0.7) = 0.45;
uniform float overlap : hint_range(0.05, 0.4) = 0.18;
uniform float debris : hint_range(10.0, 60.0, 1.0) = 40.0;
uniform float fan : hint_range(0.3, 1.5) = 0.9;
// 0-1: big world (lit, dark), 2-3: impactor (lit, dark), 4-5: molten (bright, deep), 6: debris
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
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

// A turning, lit world of radius 1 at local point lp; `spin` noise tiles per loop.
vec4 world(vec2 lp, float t, float spin, float offset, int first, bool dith) {
	float z = sqrt(max(0.0, 1.0 - dot(lp, lp)));
	vec2 sph = lp / (z + 1.0) * 0.5 + 0.5;
	float rock = fbm(vec2(sph.x * size + t / PI * size * spin + offset, sph.y * size));
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	float lit = dot(vec3(lp, z), normalize(vec3(light, 0.6))) + (rock - 0.5) * 0.5;
	return (lit > 0.1 || (lit > -0.1 && dith)) ? colors[first] : colors[first + 1];
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	float r_big = 0.5;
	float r_small = 0.5 * ratio;
	vec2 c_big = vec2(-0.2, 0.05);
	vec2 hit_dir = normalize(vec2(1.0, -0.35));
	vec2 c_small = c_big + hit_dir * (r_big + r_small - overlap);
	vec2 impact = c_big + hit_dir * (r_big - overlap * 0.5);
	vec2 up = vec2(-hit_dir.y, hit_dir.x);
	vec4 col = vec4(0.0);

	// The debris fan: thrown out sideways from the impact, streaming once per loop.
	for (int j = 0; j < 60; j++) {
		float fj = float(j);
		if (fj >= floor(debris)) {
			break;
		}
		float u = fract(hash(fj + 1.0) + t / TAU);
		float side = hash(fj + 2.0) > 0.5 ? 1.0 : -1.0;
		float a = (hash(fj + 3.0) - 0.5) * fan;
		vec2 dir = normalize(up * side * cos(a) + hit_dir * sin(a) * 0.6 + hit_dir * 0.2);
		vec2 pos = impact + dir * u * 0.85 + vec2(0.0, u * u * 0.15);
		float rad = (0.018 + hash(fj + 4.0) * 0.028) * (1.0 - u * 0.5);
		if (distance(p, pos) < rad) {
			col = u < 0.4 ? colors[4] : (u < 0.75 ? colors[5] : colors[6]);
		}
	}
	// The big world, then the impactor buried in it.
	vec2 lb = (p - c_big) / r_big;
	if (dot(lb, lb) < 1.0) {
		col = world(lb, t, 1.0, 0.0, 0, dith);
	}
	vec2 ls = (p - c_small) / r_small;
	if (dot(ls, ls) < 1.0) {
		col = world(ls, t, 2.0, 23.0, 2, dith);
	}
	// Molten rock where they meet, flickering and spraying out.
	float d_hit = distance(p, impact);
	float flicker = fbm(vec2(atan(p.y - impact.y, p.x - impact.x) / TAU * 2.0 * round(size), d_hit * size * 4.0 - t / PI * size));
	float melt_r = overlap * 0.9 + r_small * 0.22;
	if (d_hit < melt_r * (0.7 + flicker * 0.6)) {
		col = (d_hit < melt_r * 0.5 || flicker > 0.6) ? colors[4] : colors[5];
	}
	COLOR = col;
}
