shader_type canvas_item;
render_mode blend_mix;
// Obsidian world: a planet of black volcanic glass. Facets catch a hard
// highlight from the light and a cold sheen at the edge, while veins of lava
// pulse underneath. It turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float shine : hint_range(0.8, 0.99) = 0.93;
uniform float veins : hint_range(0.0, 0.06) = 0.025;
uniform float facets : hint_range(0.0, 1.0) = 0.5;
// 0-1: glass (black, dark sheen), 2: highlight, 3: rim sheen, 4-5: lava (bright, dim)
uniform vec4 colors[6] : source_color;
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
		// Facets: the surface normal is tipped a little by stepped noise, so flat
		// faces catch the light in patches.
		float fx = floor(fbm(g * 2.0) * 6.0) / 6.0 - 0.5;
		float fy = floor(fbm(g * 2.0 + 5.0) * 6.0) / 6.0 - 0.5;
		vec3 nf = normalize(vec3(n.x + fx * facets * 0.6, -n.y + fy * facets * 0.6, n.z));
		vec3 light = normalize(vec3(light_origin.x * 2.0 - 1.0, -(light_origin.y * 2.0 - 1.0), 0.7));
		vec3 half_v = normalize(light + vec3(0.0, 0.0, 1.0));
		float spec = dot(nf, half_v);
		float diffuse = dot(nf, light);
		col = diffuse > 0.3 ? colors[1] : colors[0];
		if (spec > shine) {
			col = colors[2];
		} else if (spec > shine - 0.05 && dith) {
			col = colors[3];
		}
		// Cold sheen round the edge.
		if (n.z < 0.3 && diffuse > -0.2 && dith) {
			col = colors[3];
		}
		// Lava veins pulsing beneath the glass, twice per loop.
		float vein = abs(fbm(g + 7.0) - 0.5);
		float pulse = 0.5 + 0.5 * sin(t * 2.0 + fbm(g * 2.0 + 9.0) * 6.0);
		if (vein < veins * (0.7 + pulse * 0.6)) {
			col = vein < veins * 0.4 ? colors[4] : colors[5];
		}
	}
	COLOR = col;
}
