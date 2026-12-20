shader_type canvas_item;
render_mode blend_mix;
// Hurricane world: oceans and continents with several giant cyclones on the
// surface, each a spiral of cloud round a clear eye, spinning twice per loop.
// The planet turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float land : hint_range(0.0, 1.0) = 0.55;
uniform float storms : hint_range(1.0, 5.0, 1.0) = 3.0;
uniform float storm_size : hint_range(0.2, 0.7) = 0.45;
uniform float arms : hint_range(1.0, 4.0, 1.0) = 2.0;
// 0-1: ocean (shallow, deep), 2-3: land (lit, dark), 4-5: cloud (white, grey), 6: shadow
uniform vec4 colors[7] : source_color;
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
		vec3 here = vec3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat));
		float d = distance(uv, light_origin);
		bool dark = d > light_border_1 + (fbm(g * 2.0) - 0.5) * 0.06;
		float ground = fbm(g);
		if (ground > land) {
			col = dark ? colors[3] : colors[2];
		} else {
			col = (ground > land - 0.05 || !dark) ? colors[0] : colors[1];
		}
		// Scattered cloud.
		float cloud = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 3.0));
		if (cloud > 0.68) {
			col = dark ? colors[5] : colors[4];
		}
		// Cyclones: spirals of cloud fixed to the surface, spinning twice per loop.
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			if (fk >= floor(storms)) {
				break;
			}
			float clon = hash(fk + 1.0) * TAU;
			float clat = (hash(fk + 2.0) - 0.5) * 1.6;
			vec3 centre = vec3(sin(clon) * cos(clat), sin(clat), cos(clon) * cos(clat));
			float radius = storm_size * (0.6 + hash(fk + 3.0) * 0.6);
			float rho = acos(clamp(dot(here, centre), -1.0, 1.0)) / radius;
			if (rho < 1.0) {
				vec3 e1 = normalize(cross(centre, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
				vec3 e2 = cross(centre, e1);
				float phi = atan(dot(here, e2), dot(here, e1));
				float spin = clat > 0.0 ? 1.0 : -1.0; // opposite ways in the two hemispheres
				float na = floor(arms);
				float swirl = sin(phi * na + log(max(rho, 0.02)) * 4.0 * spin - t * 2.0 * spin);
				float v = swirl * 0.5 + 0.5 + (1.0 - rho) * 0.35 + (fbm(g * 3.0) - 0.5) * 0.3;
				if (rho < 0.1) {
					col = colors[6]; // the eye
				} else if (v > 0.75 * (0.6 + rho * 0.5)) {
					col = dark ? colors[5] : colors[4];
				} else if (v > 0.55 * (0.6 + rho * 0.5) && dith) {
					col = colors[5];
				}
			}
		}
		if (d > light_border_2 && dith) {
			col = col * vec4(0.7, 0.7, 0.8, 1.0);
		}
	}
	COLOR = col;
}
