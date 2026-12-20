shader_type canvas_item;
render_mode blend_mix;
// Asteroid belt: a tilted ring of tumbling rocks in a haze of dust. Inner rocks
// go round twice per loop, outer ones once (time 0 -> 2*PI with time_speed 1).
// Rocks on the far side are dimmer. Drawn on a layer bigger than the body
// (planet_scale = layer / body); the belt's outer edge is near the frame.

uniform float pixels : hint_range(10, 600) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float inner : hint_range(0.2, 0.8) = 0.5;
uniform float outer : hint_range(0.5, 1.0) = 0.92;
uniform float flatten : hint_range(0.15, 0.7) = 0.34;
uniform float rocks : hint_range(8.0, 64.0, 1.0) = 40.0;
uniform float rock_size : hint_range(0.01, 0.08) = 0.035;
uniform float dust : hint_range(0.0, 1.0) = 0.5;
// 0-2: rock light -> dark, 3: dust, 4: ice glints
uniform vec4 colors[5] : source_color;
uniform float size = 8.0;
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
	vec2 p = (uv - 0.5) * planet_scale; // body space, centred
	float t = time * time_speed;
	// Into the belt's own plane: undo the tilt and the flattening.
	float c = cos(rotation);
	float s = sin(rotation);
	vec2 q = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	q.y /= flatten;
	float r = length(q);
	float ang = atan(q.y, q.x);
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec4 col = vec4(0.0);

	// Dust: a hazy band that drifts round with the rocks (one turn per loop).
	if (r > inner && r < outer) {
		float k = (r - inner) / (outer - inner);
		float band = 1.0 - abs(k - 0.5) * 2.0;
		float haze = fbm(vec2((ang - t) / 6.28318 * 2.0 * round(size), r * size)) * band;
		if (haze > 0.5 - dust * 0.3 && dith) {
			col = colors[3];
			col.a = q.y < 0.0 ? 0.5 : 0.8;
		}
	}
	// Rocks: the nearest one wins.
	float best = 9.0;
	for (int j = 0; j < 64; j++) {
		float fj = float(j);
		if (fj >= rocks) {
			break;
		}
		float ro = mix(inner, outer, hash(fj + 1.0));
		float speed = ro < mix(inner, outer, 0.45) ? 2.0 : 1.0;
		float a = hash(fj + 2.0) * 6.28318 + t * speed;
		vec2 pos = vec2(cos(a), sin(a) * flatten) * ro;
		pos = vec2(pos.x * c - pos.y * s, pos.x * s + pos.y * c);
		float rad = rock_size * (0.5 + hash(fj + 3.0));
		vec2 local = p - pos;
		// Lumpy outline that tumbles once per turn.
		float la = atan(local.y, local.x) + a * (hash(fj + 4.0) > 0.5 ? 1.0 : -1.0);
		float lump = 0.8 + 0.25 * sin(la * 3.0 + fj) + 0.1 * sin(la * 5.0 + fj * 2.0);
		float d = length(local) / (rad * lump);
		float depth = sin(a); // > 0: near side
		if (d < 1.0 && depth > best - 9.0 && -depth < best) {
			best = -depth;
			float lit = dot(normalize(local + vec2(0.0001)), -light) * d;
			int idx = lit > 0.35 ? 0 : (lit > -0.3 ? 1 : 2);
			if (depth < 0.0 && idx < 2) {
				idx += 1; // far side: a step darker
			}
			col = colors[idx];
			if (hash(fj + 5.0) < 0.12 && idx == 0 && d < 0.5) {
				col = colors[4];
			}
		}
	}
	COLOR = col;
}
