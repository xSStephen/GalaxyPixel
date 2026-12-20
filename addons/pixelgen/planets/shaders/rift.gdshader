shader_type canvas_item;
render_mode blend_mix;
// Rift: a jagged tear in space. Glowing edges, a swirling void inside, sparks
// crackling along the edges and shards of rock tumbling round it. Everything
// repeats once per loop (time 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float length_ : hint_range(0.3, 0.9) = 0.75;
uniform float width : hint_range(0.03, 0.2) = 0.1;
uniform float jagged : hint_range(0.0, 0.2) = 0.08;
uniform float shards : hint_range(0.0, 12.0, 1.0) = 7.0;
// 0: edge bright, 1: edge glow, 2-3: void (swirl, deep), 4: shards, 5: sparks
uniform vec4 colors[6] : source_color;
uniform float size = 5.0;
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

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec4 col = vec4(0.0);

	// The tear runs along y; its centre line zigzags and it tapers to points.
	float half_len = length_ * 0.5;
	float k = p.y / half_len; // -1..1 along the tear
	float centre = (fbm(vec2(p.y * size * 3.0, 0.5)) - 0.5) * jagged * 4.0;
	float w = width * 0.5 * (1.0 - k * k) * (0.7 + fbm(vec2(p.y * size * 5.0, 3.0)) * 0.6);
	float off = abs(p.x - centre);
	// Glow round the tear.
	if (abs(k) < 1.1 && off < w * 2.6 + 0.02 && dith) {
		col = colors[1];
		col.a = 0.6;
	}
	if (abs(k) < 1.0 && off < w + 0.012) {
		col = colors[0];
	}
	if (abs(k) < 1.0 && off < w) {
		// Inside: a void that swirls round the middle, once per loop.
		vec2 q = vec2((p.x - centre) / max(w, 0.001), k);
		float ang = atan(q.y, q.x);
		float swirl = fbm(vec2((ang - t) / TAU * 2.0 * round(size), length(q) * size));
		col = swirl > 0.55 ? colors[2] : colors[3];
		// Stars far away on the other side.
		if (rand(floor(uv * pixels) * 0.37) > 0.985) {
			col = colors[0];
		}
	}
	// Sparks crackling along the edges, flickering.
	float side = p.x - centre;
	float spark = fbm(vec2(p.y * size * 8.0, t / PI * size + (side > 0.0 ? 3.0 : 0.0)));
	if (abs(k) < 0.95 && abs(off - w) < 0.02 + spark * 0.02 && spark > 0.7) {
		col = colors[5];
	}
	// Shards: rocks tumbling round the tear on tilted orbits, once per loop.
	for (int j = 0; j < 12; j++) {
		float fj = float(j);
		if (fj >= floor(shards)) {
			break;
		}
		float a = hash(fj + 1.0) * TAU + t * (hash(fj + 2.0) > 0.5 ? 1.0 : -1.0);
		float orbit = 0.12 + hash(fj + 3.0) * 0.25;
		vec2 pos = vec2(cos(a) * orbit, sin(a) * orbit * 1.6 + (hash(fj + 4.0) - 0.5) * half_len);
		vec2 lp = p - pos;
		float spin = a * 2.0;
		lp = vec2(lp.x * cos(spin) - lp.y * sin(spin), lp.x * sin(spin) + lp.y * cos(spin));
		float rad = 0.012 + hash(fj + 5.0) * 0.018;
		if (abs(lp.x) + abs(lp.y) * 1.6 < rad * 1.4) {
			col = lp.x + lp.y > 0.0 ? colors[4] : colors[3];
		}
	}
	COLOR = col;
}
