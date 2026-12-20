shader_type canvas_item;
render_mode blend_mix;
// Ice moon: a smooth shell of ice criss-crossed by long reddish cracks, with a
// few craters, and blue light from the ocean underneath showing through the
// youngest cracks. It turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float cracks : hint_range(2.0, 10.0, 1.0) = 5.0;
uniform float crack_width : hint_range(0.01, 0.1) = 0.04;
uniform float glow : hint_range(0.0, 1.0) = 0.3;
uniform float craters : hint_range(0.0, 1.0) = 0.3;
// 0-2: ice lit -> shadow, 3-4: cracks (rust, dark), 5: ocean glow
uniform vec4 colors[6] : source_color;
uniform float size = 4.0;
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
		// Surface coordinates: two noise tiles round the moon.
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float d = distance(uv, light_origin);
		float frost = fbm(g);
		float shade = d + (frost - 0.5) * 0.2;
		col = shade < light_border_1 ? colors[0] : (shade < light_border_2 ? colors[1] : colors[2]);
		if (shade > light_border_1 && shade < light_border_1 + (1.0 / pixels) * dither_size * 2.0 && dith) {
			col = colors[0];
		}
		// Cracks: long bands that wind round the moon, each a whole number of times.
		float nc = floor(cracks);
		for (int k = 0; k < 10; k++) {
			float fk = float(k);
			if (fk >= nc) {
				break;
			}
			float h1 = rand(vec2(fk * 1.7, 3.0));
			float h2 = rand(vec2(fk * 2.3, 5.0));
			float wind = floor(1.0 + h1 * 2.0);
			// A great circle-ish band: latitude that swings with longitude.
			float band = sin(lon * wind + h2 * TAU) * (0.4 + h1 * 0.6) + (fbm(g * 2.0 + fk) - 0.5) * 0.25;
			float dist = abs(lat - band);
			if (dist < crack_width) {
				bool young = rand(vec2(fk, 9.0)) < glow;
				col = young ? (dist < crack_width * 0.5 ? colors[5] : colors[3]) : (dist < crack_width * 0.5 ? colors[4] : colors[3]);
			}
		}
		// A few fresh craters.
		vec2 cell = floor(g);
		float hc = rand(cell + vec2(0.31, 0.77));
		vec2 f = fract(g) - 0.5;
		if (hc < craters * 0.4 && length(f) < 0.18) {
			col = length(f) < 0.12 ? colors[1] : colors[0];
		}
	}
	COLOR = col;
}
