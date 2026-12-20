shader_type canvas_item;
render_mode blend_mix;
// Ring galaxy: a round glowing core, a dark gap, then a bright clumpy ring of
// young star clusters, seen at a tilt. Faint spokes join the core to the ring.
// The ring turns once and the clusters twinkle through one loop
// (time 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float tilt : hint_range(1.0, 3.0) = 1.8;
uniform float ring_radius : hint_range(0.2, 0.45) = 0.36;
uniform float ring_width : hint_range(0.02, 0.12) = 0.06;
uniform float core_radius : hint_range(0.03, 0.15) = 0.08;
uniform float offset : hint_range(0.0, 0.1) = 0.04;
uniform float spokes : hint_range(0.0, 8.99) = 5.0;
uniform float clusters : hint_range(0.0, 1.0) = 0.5;
// 0-1: core bright -> dim, 2: ring clusters, 3: ring, 4: ring dim and spokes,
// 5: faint halo, 6: stars
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

// Repeats every 2*round(size) cells across, so the ring's noise wraps around it.
float rand(vec2 coord) {
	coord.x = mod(coord.x, 2.0 * round(size));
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

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(41.31, 289.73)) + seed * 7.13) * 43758.5453);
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
	p.y *= tilt;
	float period = 2.0 * round(size);
	vec4 col = vec4(0.0);

	// The ring sits a little off the core, as after the collision that made it.
	vec2 rp = p - vec2(offset, 0.0);
	float r = length(rp);
	float ang = atan(rp.y, rp.x) - t;
	vec2 polar = vec2(ang / TAU * period, r * size * 2.0);
	float n = fbm(polar);
	float band = 1.0 - abs(r - ring_radius) / (ring_width * (0.7 + n * 0.8));
	float halo = 1.0 - length(p) / (ring_radius + ring_width * 2.0);

	// Faint glow: a dithered haze outside the ring, sparse wisps in the gap.
	float wisp = fbm(p * size * 1.5 + 3.0);
	if (halo > 0.0 && dith && (r > ring_radius ? wisp + halo * 0.5 > 0.5 : wisp > 0.62)) {
		col = colors[5];
	}
	// Spokes: whole counts so the turning ring brings them back round.
	float spoke = cos(floor(spokes) * ang) * 0.5 + 0.5;
	if (r > core_radius && r < ring_radius && spoke > 0.9 - n * 0.15 && floor(spokes) > 0.0 && dith) {
		col = colors[4];
	}
	// The ring, clumped by the noise.
	if (band > 0.0) {
		float v = band + n - 0.5;
		if (v > 0.55) {
			col = colors[3];
		} else if (v > 0.25 || (v > 0.1 && dith)) {
			col = colors[4];
		}
		// Star clusters: cells along the ring that turn with it.
		vec2 cell = floor(vec2(polar.x * 2.0, r * pixels / 4.0));
		cell.x = mod(cell.x, period * 2.0);
		float h = hash(cell);
		if (h < clusters * 0.5 && v > 0.35 && sin(t + h * 60.0) > -0.3) {
			col = colors[2];
		}
	}
	// The core: round in the disc's own plane, so squashed like the ring.
	float core = 1.0 - length(p) / core_radius + (fbm(p * size * 3.0) - 0.5) * 0.5;
	if (core > 0.45) {
		col = colors[0];
	} else if (core > 0.0 || (core > -0.25 && dith)) {
		col = colors[1];
	}
	// A few field stars, twinkling.
	vec2 sc = floor(uv * pixels / 6.0);
	float sh = hash(sc + 17.0);
	if (sh < 0.06 && mod(floor(uv * pixels), 6.0) == vec2(3.0) && sin(t + sh * 90.0) > -0.2 && col.a == 0.0) {
		col = colors[6];
	}
	COLOR = col;
}
