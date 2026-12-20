shader_type canvas_item;
render_mode blend_mix;
// Dyson sphere: a star wrapped in an unfinished shell of panels. Light pours
// out through the gaps; panels catch it on their lit side and show small
// lights on the dark side. The shell turns once per loop (time 0 -> 2*PI with
// time_speed 1). Drawn on a layer a little bigger than the shell, for the glow.

uniform float pixels : hint_range(10, 600) = 130.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.3;
uniform float panels : hint_range(6.0, 30.0, 1.0) = 14.0;
uniform float built : hint_range(0.2, 1.0) = 0.65;
uniform float frame_width : hint_range(0.02, 0.3) = 0.12;
uniform float glow : hint_range(0.0, 0.15) = 0.08;
// 0-1: star (core, surface), 2-4: panels light -> dark, 5: struts, 6: glow and lights
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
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

// Hash of a whole panel number, wrapped to one turn of the shell.
float panel_hash(vec2 cell, float salt) {
	cell.x = mod(cell.x, floor(panels) * 2.0);
	return fract(sin(dot(cell, vec2(12.9898, 78.233)) + salt + seed) * 43758.5453);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale; // body space, centred: the shell's radius is 0.5
	float t = time * time_speed;
	float r = length(p) * 2.0;
	vec4 col = vec4(0.0);

	// Glow around the shell, leaking out more where the shell is open.
	if (r >= 1.0 && r < 1.0 + glow * 2.0) {
		float g = 1.0 - (r - 1.0) / (glow * 2.0);
		if (dith && g > 0.0) {
			col = colors[6];
			col.a = g > 0.5 ? 0.8 : 0.4;
		}
	}
	if (r < 1.0) {
		// Turn the shell: rotate the point on the sphere about a tilted axis.
		float z = sqrt(1.0 - r * r);
		vec3 n = vec3(p * 2.0, z);
		float ct = cos(rotation);
		float st = sin(rotation);
		n = vec3(n.x * ct - n.y * st, n.x * st + n.y * ct, n.z);
		float lon = atan(n.x, n.z) + t; // one turn per loop
		float lat = asin(clamp(n.y, -1.0, 1.0));
		// Panels: `panels` around, half as many from pole to pole.
		float np = floor(panels);
		vec2 g = vec2(lon / TAU * np * 2.0, (lat / PI + 0.5) * np);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float h = panel_hash(cell, 0.0);
		bool strut = f.x < frame_width || f.y < frame_width;
		bool panel = h < built;
		// The star seen through a gap: boiling surface, hot in the middle.
		float boil = fbm(vec2(lon / 6.28318 * 2.0 * round(size), lat * size));
		vec4 star = (boil + (1.0 - r) * 0.6 > 0.75) ? colors[0] : colors[1];
		vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		float lit = dot(vec3(p * 2.0, z), normalize(vec3(light, 0.6)));
		if (strut) {
			col = lit > 0.0 ? colors[5] : colors[4];
		} else if (panel) {
			float shade = lit + (h - 0.5) * 0.3;
			col = shade > 0.45 ? colors[2] : (shade > -0.1 || (shade > -0.3 && dith) ? colors[3] : colors[4]);
			// Lights on the dark side, a few per panel.
			if (shade < -0.1 && panel_hash(cell, 7.0) < 0.35 && length(f - 0.55) < 0.15) {
				col = colors[6];
			}
		} else {
			col = star;
		}
	}
	COLOR = col;
}
