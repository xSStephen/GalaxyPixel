shader_type canvas_item;
render_mode blend_mix;
// Pulsating star: a star that swells and shrinks once per loop. Swollen, it
// cools and reddens; shrunk, it burns hot and bright. Its surface boils and its
// glow breathes with it (time 0 -> 2*PI with time_speed 1). Drawn on a layer a
// bit bigger than the star (planet_scale = layer / star at its largest).

uniform float pixels : hint_range(10, 600) = 150.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.5;
uniform float swing : hint_range(0.05, 0.3) = 0.16;
uniform float glow : hint_range(0.05, 0.3) = 0.16;
// 0-1: hot (light, dark), 2-3: cool (light, dark), 4: glow
uniform vec4 colors[5] : source_color;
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
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	// 1: swollen and cool, -1: small and hot. Offset so the switch from hot to cool
	// never falls exactly on the first frame (rounding would split it).
	float beat = sin(t + 0.4);
	float radius = 0.5 / (1.0 + swing) * (1.0 + swing * beat);
	float r = length(p) / radius;
	vec4 col = vec4(0.0);
	bool cool = beat > 0.0;
	float glow_r = 1.0 + glow * (2.0 - beat);
	if (r < glow_r && (r < 1.0 + (glow_r - 1.0) * 0.45 || dith)) {
		col = colors[4];
		col.a = r < 1.0 + (glow_r - 1.0) * 0.45 ? 0.85 : 0.5;
	}
	if (r < 1.0) {
		float z = sqrt(1.0 - r * r);
		vec2 q = p / radius;
		float c = cos(rotation);
		float s = sin(rotation);
		q = vec2(q.x * c - q.y * s, q.x * s + q.y * c);
		float lon = atan(q.x, z) + t;
		float lat = asin(clamp(q.y, -1.0, 1.0));
		float cells = fbm(vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size));
		float v = cells * 0.7 + z * 0.5;
		// Between swollen and shrunk, the two colour sets dither into each other.
		bool use_cool = cool;
		if (abs(beat) < 0.3 && dith) {
			use_cool = !use_cool;
		}
		col = v > 0.7 ? (use_cool ? colors[2] : colors[0]) : (use_cool ? colors[3] : colors[1]);
	}
	COLOR = col;
}
