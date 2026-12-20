shader_type canvas_item;
render_mode blend_mix;
// Rogue planet: a world adrift with no sun. Almost black, lit only by a thin
// rim of starlight, with frost that glints and faint cracks of inner heat.
// It turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float rim : hint_range(0.0, 0.3) = 0.12;
uniform float frost : hint_range(0.0, 1.0) = 0.4;
uniform float heat : hint_range(0.0, 0.08) = 0.025;
// 0: rim light, 1-3: surface mid -> deepest, 4: frost glints, 5: heat cracks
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
		float ground = fbm(g);
		col = ground > 0.58 ? colors[1] : (ground > 0.45 ? colors[2] : colors[3]);
		// Starlight only grazes the edge, on the side of the brightest stars.
		vec2 side = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		float edge = 1.0 - n.z;
		float facing = dot(normalize(p + vec2(0.0001)), side);
		if (edge > 1.0 - rim * 2.0 && facing > 0.2) {
			col = (edge > 1.0 - rim && facing > 0.5) ? colors[0] : (dith ? colors[0] : colors[1]);
		}
		// Heat from inside, seeping up through cracks.
		float crack = abs(fbm(g * 2.0 + 4.0) - 0.5);
		if (crack < heat) {
			col = colors[5];
		}
		// Frost: tiny glints that catch the starlight, each on its own beat.
		vec2 cell = floor(g * 4.0);
		float h = rand(cell * 0.25 + vec2(0.13, 0.57));
		float glint = sin(t * 2.0 + h * TAU);
		if (h < frost * 0.25 && glint > 0.7 && length(fract(g * 4.0) - 0.5) < 0.25) {
			col = colors[4];
		}
	}
	COLOR = col;
}
