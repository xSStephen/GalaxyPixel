shader_type canvas_item;
render_mode blend_mix;
// Canyon world: a desert plateau cut by a network of deep canyons. Their walls
// show layers of rock, the wall facing away from the light is in shadow, and a
// river runs along the bottom. It turns once per loop (time 0 -> 2*PI with
// time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float canyon_width : hint_range(0.02, 0.15) = 0.07;
uniform float strata : hint_range(2.0, 6.0, 1.0) = 4.0;
uniform float river : hint_range(0.0, 0.3) = 0.15;
// 0-1: plateau (lit, dark), 2-3: rock layers, 4: shadowed wall, 5: river, 6: dust haze
uniform vec4 colors[7] : source_color;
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
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float d = distance(uv, light_origin);
		bool dark = d > light_border_1 + (fbm(g * 2.0) - 0.5) * 0.06;
		col = dark ? colors[1] : colors[0];
		if (!dark && d > light_border_1 - (1.0 / pixels) * dither_size * 2.0 && dith) {
			col = colors[1];
		}
		// Canyons: where the terrain noise crosses its middle.
		float h = fbm(g);
		float k = abs(h - 0.5) / canyon_width; // 0 at the bottom, 1 at the rim
		if (k < 1.0) {
			// Which wall: the one whose slope faces away from the light is shadowed.
			vec2 to_light = normalize(light_origin - uv + vec2(0.0001));
			float ahead = fbm(g + to_light * 0.15);
			bool shadow_wall = (h - 0.5) * (ahead - h) > 0.0;
			float layer = floor(k * floor(strata));
			col = mod(layer, 2.0) < 1.0 ? colors[2] : colors[3];
			if (shadow_wall || dark) {
				col = colors[4];
			}
			if (k < river) {
				col = colors[5];
			}
		}
		// Dust haze drifting over the plateau, two noise tiles per loop.
		float haze = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 4.0));
		if (haze > 0.7 && dith && k > 1.0) {
			col = colors[6];
		}
	}
	COLOR = col;
}
