shader_type canvas_item;
render_mode blend_mix;
// Terraforming world: a barren planet being made green. One side is still bare
// rock; the other already has land, seas and clouds. Along the frontier a line
// of terraformers glows and pulses. It turns once per loop (time 0 -> 2*PI with
// time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float progress : hint_range(-0.8, 0.8) = 0.0;
uniform float front_lon : hint_range(0.0, 6.28) = 1.0;
uniform float front_tilt : hint_range(-1.0, 1.0) = 0.4;
uniform float sea : hint_range(0.0, 1.0) = 0.45;
// 0-1: bare rock (lit, dark), 2-3: green (lit, dark), 4: sea, 5: terraformers, 6: clouds
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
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

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = uv * 2.0 - 1.0;
	float r2 = dot(p, p);
	vec4 col = vec4(0.0);
	if (r2 < 1.0) {
		float t = time * time_speed;
		float c = cos(rotation);
		float s = sin(rotation);
		vec3 n = vec3(p, sqrt(1.0 - r2));
		vec3 m = vec3(n.x * c - n.y * s, n.x * s + n.y * c, n.z);
		float lon = atan(m.x, m.z) + t;
		float lat = asin(clamp(m.y, -1.0, 1.0));
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float d = distance(uv, light_origin);
		bool dark = d > light_border_1 + (fbm(g) - 0.5) * 0.08;
		// Which side of the frontier: a tilted great circle fixed to the surface,
		// roughened by noise so it looks like a front, not a line.
		vec3 here = vec3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat));
		vec3 axis = normalize(vec3(sin(front_lon), front_tilt, cos(front_lon)));
		float side = dot(here, axis) + progress + (fbm(g * 2.0 + 5.0) - 0.5) * 0.3;
		float land = fbm(g + vec2(0.0, 2.3));
		if (side > 0.0) {
			col = land < sea ? colors[4] : (dark ? colors[3] : colors[2]);
			// Clouds over the living side, drifting with the turn.
			float cloud = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 7.0));
			if (cloud > 0.66 && side > 0.06) {
				col = colors[6];
			}
		} else {
			col = dark ? colors[1] : colors[0];
			if (d > light_border_1 && d < light_border_1 + (1.0 / pixels) * dither_size * 2.0 && dith) {
				col = colors[0];
			}
		}
		// The terraformers: a dotted line of machines on the front, pulsing.
		if (abs(side) < 0.045) {
			// Dots spaced along the front whichever way it runs.
			float dots = fract(dot(here, vec3(7.0, 11.0, 5.0)) * 2.0);
			float pulse = sin(t * 2.0 + lon * 3.0);
			col = (dots < 0.35 && pulse > -0.3) ? colors[5] : colors[1];
		}
		if (d > light_border_2 && dith && col != colors[5]) {
			col = col * vec4(0.7, 0.7, 0.8, 1.0);
		}
	}
	COLOR = col;
}
