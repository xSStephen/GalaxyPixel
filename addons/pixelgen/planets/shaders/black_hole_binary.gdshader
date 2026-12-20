shader_type canvas_item;
render_mode blend_mix;
// Black hole binary: two black holes, each with its own small bright disk,
// circling each other inside a wide, faint shared disk, sending out ripples
// of gravitational waves. One orbit per loop (time 0 -> 2*PI with time_speed
// 1). Drawn on a layer bigger than the pair (planet_scale = layer / body).

uniform float pixels : hint_range(10, 900) = 250.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.5;
uniform float separation : hint_range(0.3, 0.7) = 0.5;
uniform float hole : hint_range(0.05, 0.15) = 0.09;
uniform float tilt : hint_range(0.2, 0.6) = 0.35;
uniform float ripples : hint_range(2.0, 6.0, 1.0) = 4.0;
// 0: holes, 1: photon rims, 2-4: disks bright -> dark, 5: ripples
uniform vec4 colors[6] : source_color;
uniform float size = 6.0;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

// A small disk round a hole at q (flattened coordinates); bright towards the hole.
vec4 small_disk(vec2 q, float t, bool dith) {
	float r = length(q);
	if (r < hole * 1.3 || r > hole * 3.2) {
		return vec4(0.0);
	}
	float k = (r - hole * 1.3) / (hole * 1.9);
	float swirl = fbm(vec2((atan(q.y, q.x) - t * 3.0) / TAU * 2.0 * round(size), r * size * 6.0));
	float v = (1.0 - k) * 0.8 + swirl * 0.45;
	if (v > 0.85) return colors[2];
	if (v > 0.6) return colors[3];
	if (v > 0.4 || (v > 0.3 && dith)) return colors[4];
	return vec4(0.0);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 flat_p = vec2(p.x, p.y / tilt); // into the orbit's plane
	float r = length(flat_p);
	vec4 col = vec4(0.0);

	// Gravitational waves: faint rings moving outward, a new one as each fades.
	float nr = floor(ripples);
	float wave = fract(r / 1.3 * nr - t / TAU * nr);
	float spiral = fract(atan(flat_p.y, flat_p.x) / TAU * 2.0 + r * 1.5 - t / TAU * 2.0);
	if (r > separation * 0.9 && r < 1.3 && wave < 0.08 && spiral < 0.75 && dith) {
		col = colors[5];
	}
	// The shared disk: wide and faint, round both holes.
	if (r > separation * 1.25 && r < separation * 2.1) {
		float k = (r - separation * 1.25) / (separation * 0.85);
		float grain = fbm(vec2((atan(flat_p.y, flat_p.x) - t) / TAU * 2.0 * round(size), r * size * 2.0));
		if ((1.0 - k) * 0.5 + grain * 0.5 > 0.5 && dith) {
			col = colors[4];
		}
	}
	// The two holes, opposite each other on the orbit; the nearer one drawn last.
	float a = t + 0.3;
	vec2 o = vec2(cos(a), sin(a)) * separation * 0.5;
	vec2 holes[2] = {o, -o};
	int first = sin(a) > 0.0 ? 1 : 0; // the one further away (sin < 0 is behind)
	for (int i = 0; i < 2; i++) {
		int h = i == 0 ? first : 1 - first;
		vec2 hc = holes[h];
		vec2 q = flat_p - hc;
		vec2 screen_q = vec2(q.x, q.y * tilt);
		// Far half of its disk, then the hole, then the near half.
		vec4 d = small_disk(q, t, dith);
		if (q.y < 0.0 && d.a > 0.0) {
			col = d;
		}
		float rh = length(screen_q);
		if (rh < hole * 1.15) {
			col = rh < hole ? colors[0] : colors[1];
		}
		if (q.y >= 0.0 && d.a > 0.0) {
			col = d;
		}
	}
	COLOR = col;
}
