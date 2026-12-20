shader_type canvas_item;
render_mode blend_mix;
// Ringworld: a vast artificial band round a small star, seen at a tilt. On the
// far side you see the lit inner surface (land, seas and the shadows of the
// shade panels); on the near side the dark outer hull. The ring turns once per
// loop (time 0 -> 2*PI with time_speed 1). Fills its frame (radius 0.45).

uniform float pixels : hint_range(10, 600) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.25;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float tilt : hint_range(0.1, 1.2) = 0.42;
uniform float band : hint_range(0.02, 0.2) = 0.07;
uniform float shades : hint_range(2.0, 12.0, 1.0) = 6.0;
uniform float sea : hint_range(0.0, 1.0) = 0.45;
uniform float star_size : hint_range(0.02, 0.12) = 0.05;
// 0: star, 1: star glow, 2-3: land (light, dark), 4: sea, 5-6: hull (light, dark)
uniform vec4 colors[7] : source_color;
uniform float size = 4.0;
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

// Colour of the ring at angle `theta`, height `y` (-1..1), on the inner (lit) or outer side.
vec4 ring_at(float theta, float y, bool inner, float t, bool dith) {
	if (!inner) {
		float panel = fract((theta + t) / TAU * 48.0);
		return (abs(y) > 0.8 || panel < 0.08) ? colors[5] : colors[6];
	}
	if (abs(y) > 0.82) {
		return colors[5]; // the rim walls
	}
	float a = theta + t;
	float land = fbm(vec2(a / TAU * 2.0 * round(size) * 2.0, y * size * 0.5));
	vec4 c = land > sea ? (land > sea + 0.12 ? colors[3] : colors[2]) : colors[4];
	// Shadows of the shade panels, which turn with the ring's own day.
	float ns = floor(shades);
	float shadow = fract((theta - t) / TAU * ns);
	if (shadow < 0.22 || (shadow < 0.3 && dith)) {
		c = c * vec4(0.45, 0.45, 0.55, 1.0);
	}
	return c;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	float R = 0.45;
	float h = band * 0.5;
	float ct = cos(tilt);
	float st = sin(tilt);
	vec4 col = vec4(0.0);

	// The ring: a band of radius R and height 2h, tipped back by `tilt`.
	// For this pixel, x fixes cos(theta); the two solutions are the far and near side.
	vec4 far_side = vec4(0.0);
	vec4 near_side = vec4(0.0);
	if (abs(p.x) < R) {
		float cth = p.x / R;
		float sth = sqrt(1.0 - cth * cth);
		for (int k = 0; k < 2; k++) {
			float sn = k == 0 ? -sth : sth; // far side is the upper one on screen
			float y = (p.y - R * sn * st) / ct; // height on the band
			if (abs(y) < h) {
				float theta = atan(sn, cth);
				// Far side: we see its lit inside; near side: its outer hull.
				vec4 ring = ring_at(theta, y / h, k == 0, t, dith);
				if (k == 0) {
					far_side = ring;
				} else {
					near_side = ring;
				}
			}
		}
	}
	// Back to front: far side, the star and its glow, near side.
	col = far_side;
	float rs = length(p);
	if (rs < star_size * 2.2 && (rs < star_size * 1.5 || dith)) {
		col = colors[1];
	}
	if (rs < star_size) {
		col = colors[0];
	}
	if (near_side.a > 0.0) {
		col = near_side;
	}
	COLOR = col;
}
