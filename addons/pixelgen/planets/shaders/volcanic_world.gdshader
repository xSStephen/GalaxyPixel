shader_type canvas_item;
render_mode blend_mix;
// Volcanic world: dark rock split by glowing lava, with volcanoes throwing up
// plumes of ash and sparks. Near the edge the plumes rise past the planet's
// outline. The planet turns once per loop (time 0 -> 2*PI with time_speed 1).
// Drawn on a layer a little bigger than the planet (planet_scale), for the plumes.

uniform float pixels : hint_range(10, 600) = 130.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.3;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.42;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.6;
uniform float lava : hint_range(0.0, 0.1) = 0.035;
uniform float volcanoes : hint_range(1.0, 8.0, 1.0) = 5.0;
uniform float plume_height : hint_range(0.05, 0.3) = 0.16;
// 0-2: rock light -> dark, 3-4: lava (bright, deep), 5-6: ash (light, dark)
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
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

// A point on the sphere at longitude `lon` (turning with the planet) and latitude `lat`.
vec3 on_sphere(float lon, float lat) {
	return vec3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat));
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale * 2.0; // planet radius 1, centred
	float t = time * time_speed;
	float c = cos(rotation);
	float s = sin(rotation);
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec4 col = vec4(0.0);
	float r2 = dot(p, p);

	if (r2 < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r2));
		vec3 m = vec3(n.x * c - n.y * s, n.x * s + n.y * c, n.z);
		float lon = atan(m.x, m.z) + t;
		float lat = asin(clamp(m.y, -1.0, 1.0));
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float rock = fbm(g);
		float d = distance(p * 0.5 + 0.5, light_origin);
		float shade = d + (rock - 0.5) * 0.3;
		col = shade < light_border_1 ? colors[0] : (shade < light_border_2 ? colors[1] : colors[2]);
		if (shade > light_border_1 && shade < light_border_1 + (1.0 / pixels) * dither_size * 2.0 && dith) {
			col = colors[0];
		}
		// Lava: where a second noise crosses its middle, brighter in the thick of it.
		float flow = abs(fbm(g * 2.0 + 7.0) - 0.5); // a whole multiple, so it wraps
		if (flow < lava) {
			col = flow < lava * 0.5 ? colors[3] : colors[4];
		}
	}
	// Volcanoes and their plumes.
	for (int k = 0; k < 8; k++) {
		float fk = float(k);
		if (fk >= floor(volcanoes)) {
			break;
		}
		vec3 v = on_sphere(hash(fk + 1.0) * TAU - t, (hash(fk + 2.0) - 0.5) * 2.2);
		// Back into the screen: undo the tilt.
		vec3 w = vec3(v.x * c + v.y * s, -v.x * s + v.y * c, v.z);
		if (w.z < -0.05) {
			continue; // on the far side
		}
		vec2 base = w.xy;
		vec2 up = normalize(base + vec2(0.0001)) * (1.0 - w.z) + vec2(0.0, -1.0) * w.z * 0.6;
		up = normalize(up);
		vec2 side = vec2(-up.y, up.x);
		// The vent glows.
		if (distance(p, base) < 0.07 && w.z > 0.0) {
			col = colors[3];
		}
		// Plume: sparks and ash thrown up and out, each on its own beat (twice per loop).
		for (int j = 0; j < 10; j++) {
			float fj = float(j) + fk * 10.0;
			float life = fract(hash(fj + 3.0) + t / TAU * 2.0);
			float h = plume_height * 2.0 * sin(life * PI) * (0.6 + hash(fj + 4.0) * 0.6);
			float spread = (hash(fj + 5.0) - 0.5) * life * plume_height * 1.6;
			vec2 pos = base + up * h + side * spread;
			float rad = 0.035 + life * 0.05;
			if (distance(p, pos) < rad) {
				bool behind_limb = w.z < 0.0 && r2 < 1.0;
				if (!behind_limb) {
					float lit = dot(normalize(p - pos + vec2(0.0001)), -light);
					col = life < 0.25 ? colors[3] : (lit > 0.0 ? colors[5] : colors[6]);
				}
			}
		}
	}
	COLOR = col;
}
