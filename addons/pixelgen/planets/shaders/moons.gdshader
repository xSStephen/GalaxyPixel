shader_type canvas_item;
render_mode blend_mix;
// Moons for any planet: 1 to 3 small moons on tilted orbits, one orbit per loop
// (time 0 -> 2*PI with time_speed 1). On the far half of its orbit a moon goes
// behind the planet. Drawn on top, on a layer bigger than the planet
// (planet_scale = layer size / planet size).

uniform float pixels : hint_range(10, 1000) = 240.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.4;
uniform float count : hint_range(1.0, 3.0, 1.0) = 2.0;
uniform float moon_size : hint_range(0.03, 0.15) = 0.08;
uniform float tilt : hint_range(-1.0, 1.0) = 0.3;
// 0-2: light, mid, dark
uniform vec4 colors[3] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale; // planet space, centred: the planet's radius is 0.5
	float t = time * time_speed;
	vec2 light_dir = normalize(vec2(0.5) - light_origin + vec2(0.0001));
	vec4 col = vec4(0.0);
	float best_depth = -9.0;
	for (int i = 0; i < 3; i++) {
		if (float(i) >= floor(count)) {
			break;
		}
		float fi = float(i);
		float orbit = 0.72 + fi * 0.2 + hash(fi + 1.0) * 0.1;
		float r = moon_size * (0.7 + hash(fi + 2.0) * 0.6);
		float spin = hash(fi + 3.0) > 0.25 ? 1.0 : -1.0;
		float a = hash(fi + 4.0) * 6.28318 + spin * t * (fi == 0.0 ? 1.0 : (fi == 1.0 ? 2.0 : 1.0));
		float slant = tilt + (hash(fi + 5.0) - 0.5) * 0.5;
		// Orbit seen from slightly above: a flattened, slanted ellipse.
		vec2 pos = vec2(cos(a), sin(a) * 0.32) * orbit;
		pos = vec2(pos.x * cos(slant) - pos.y * sin(slant), pos.x * sin(slant) + pos.y * cos(slant));
		float depth = sin(a); // > 0: in front of the planet
		vec2 local = p - pos;
		if (length(local) < r) {
			// Hidden behind the planet on the far half of the orbit.
			if (depth < 0.0 && length(p) < 0.5) {
				continue;
			}
			if (depth > best_depth) {
				best_depth = depth;
				// Lit from the light: brighter on the side facing it.
				float lit = dot(normalize(local + vec2(0.0001)), light_dir) * (length(local) / r);
				if (lit < -0.2) {
					col = colors[0];
				} else if (lit < 0.35 || (lit < 0.55 && dith)) {
					col = colors[1];
				} else {
					col = colors[2];
				}
			}
		}
	}
	COLOR = col;
}
