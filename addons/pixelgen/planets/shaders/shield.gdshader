shader_type canvas_item;
render_mode blend_mix;
// Shield for any planet: a bubble of hexagonal energy cells just above the
// surface. Waves of light sweep across it and impacts send out ripples. Drawn
// on top, on a layer a little bigger than the planet (planet_scale = layer /
// planet). Everything repeats once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 1000) = 125.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.25;
uniform float bubble : hint_range(0.5, 0.62) = 0.56;
uniform float cells : hint_range(4.0, 16.0, 1.0) = 9.0;
uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform float impacts : hint_range(0.0, 4.0, 1.0) = 2.0;
// 0: rim and impacts, 1: cell edges, 2: faint fill
uniform vec4 colors[3] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

// Distance to the nearest hexagon edge (0 on an edge, 0.5 in the middle).
float hex_edge(vec2 p) {
	vec2 sq = vec2(1.0, 1.7320508);
	vec2 a = mod(p, sq) - sq * 0.5;
	vec2 b = mod(p - sq * 0.5, sq) - sq * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 h = abs(g);
	return 0.5 - max(dot(h, normalize(vec2(1.0, 1.7320508))), h.x);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale; // the planet's radius is 0.5
	float r = length(p) / bubble; // 1 = the bubble's edge
	vec4 col = vec4(0.0);
	if (r < 1.0) {
		// Bend the cells round the bubble, so they crowd at the edge like a sphere.
		float z = sqrt(1.0 - r * r);
		vec2 sph = p / bubble / (z + 0.6);
		float c = cos(rotation);
		float s = sin(rotation);
		sph = vec2(sph.x * c - sph.y * s, sph.x * s + sph.y * c);
		float e = hex_edge(sph * floor(cells) * 0.5);
		// A wave of light sweeping across, once per loop.
		float wave = 0.5 + 0.5 * sin(dot(p, vec2(0.8, 0.6)) * 9.0 - t);
		float glow = strength * (0.35 + 0.65 * wave);
		if (e < 0.06 && glow > 0.45) {
			col = colors[1];
		} else if (e < 0.06 && dith && glow > 0.25) {
			col = colors[2];
		}
		// The rim is always lit.
		if (r > 0.94 || (r > 0.88 && dith)) {
			col = colors[0];
		}
		// Impacts: a hit somewhere on the shield, then a ring spreading out.
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			if (fk >= floor(impacts)) {
				break;
			}
			float phase = fract(hash(fk + 1.0) + t / TAU);
			float ha = hash(fk + 2.0) * TAU;
			vec2 hit = vec2(cos(ha), sin(ha)) * bubble * (0.4 + hash(fk + 3.0) * 0.5);
			float ring = abs(distance(p, hit) - phase * 0.35);
			if (phase < 0.6 && ring < 0.02 && (phase < 0.3 || dith)) {
				col = colors[0];
			}
			if (phase < 0.08 && distance(p, hit) < 0.04) {
				col = colors[0];
			}
		}
	}
	COLOR = col;
}
