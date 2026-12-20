shader_type canvas_item;
render_mode blend_mix;
// Wormhole: a swirling funnel of light around a dark throat. Stars seen
// through the throat are bent into arcs, and a bright ring marks the edge.
// The swirl turns once per loop (time 0 -> 2*PI with time_speed 1).
// Drawn on a layer bigger than the throat (planet_scale = layer / body).

uniform float pixels : hint_range(10, 600) = 150.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.5;
uniform float throat : hint_range(0.1, 0.4) = 0.22;
uniform float arms : hint_range(1.0, 6.0, 1.0) = 3.0;
uniform float twist : hint_range(0.0, 8.0) = 4.0;
uniform float flatten : hint_range(0.4, 1.0) = 0.75;
uniform float spin : hint_range(-1.0, 1.0, 2.0) = 1.0;
// 0: throat, 1: bent stars, 2-4: swirl bright -> faint, 5: rim
uniform vec4 colors[6] : source_color;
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
	vec2 p = (uv - 0.5) * planet_scale;
	float t = time * time_speed * spin;
	float c = cos(rotation);
	float s = sin(rotation);
	vec2 q = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	q.y /= flatten;
	float r = length(q) * 2.0; // 1 = the body's edge
	float ang = atan(q.y, q.x);
	vec4 col = vec4(0.0);

	if (r < 1.0 && r > throat) {
		// The funnel: spiral arms that wind tighter towards the throat. The
		// angle goes round whole turns, so the noise is wrapped by arms tiles.
		float na = floor(arms);
		float wind = ang * na + twist * log(r) * na - t * na;
		float swirl = 0.5 + 0.5 * sin(wind);
		float grain = fbm(vec2(wind / TAU * 2.0 * round(size) / na, r * size));
		float v = swirl * 0.7 + grain * 0.5 + (1.0 - r) * 0.35;
		float fade = smoothstep(1.0, 0.7, r);
		v *= mix(0.6, 1.0, fade);
		if (v > 0.85) {
			col = colors[2];
		} else if (v > 0.65) {
			col = colors[3];
		} else if (v > 0.45 || (v > 0.32 && dith)) {
			col = colors[4];
			col.a = r > 0.85 ? 0.6 : 1.0;
		}
	}
	if (r <= throat * 1.12 && r > throat * 0.92) {
		col = colors[5];
	} else if (r <= throat * 0.92) {
		col = colors[0];
		// Stars on the far side, bent into short arcs round the throat.
		float ring = floor(r / throat * 4.0);
		float h = hash(ring + 3.0);
		float star_a = h * 6.28318 + t * (1.0 + ring);
		float da = abs(mod(ang - star_a + 3.14159, 6.28318) - 3.14159);
		if (da < 0.35 && fract(r / throat * 4.0) > 0.4 && fract(r / throat * 4.0) < 0.6) {
			col = colors[1];
		}
	}
	COLOR = col;
}
