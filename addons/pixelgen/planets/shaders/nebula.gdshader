shader_type canvas_item;
render_mode blend_mix;
// Nebula: a glowing gas cloud with dark dust lanes and young stars, for
// backgrounds and landmarks. Fills its square and fades out at the edges. The
// gas drifts two noise tiles per loop and the stars twinkle (time 0 -> 2*PI
// with time_speed 1).

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float density : hint_range(0.0, 1.0) = 0.5;
uniform float warp : hint_range(0.0, 3.0) = 1.4;
uniform float dust : hint_range(0.0, 1.0) = 0.4;
uniform float stars : hint_range(0.0, 1.0) = 0.5;
uniform float drift : hint_range(0.0, 0.3) = 0.12;
// 0-3: gas bright -> faint, 4: second gas, 5: dust, 6: stars
uniform vec4 colors[7] : source_color;
uniform float size = 4.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 5;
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

vec2 rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 r = rotate(uv, rotation);
	// The warp drifts a little each frame but comes back: it moves on a circle.
	vec2 sway = vec2(cos(t), sin(t)) * drift;
	vec2 q = vec2(fbm(r * size + sway), fbm(r * size + vec2(5.2, 1.3) - sway));
	float gas = fbm(r * size + q * warp * 2.0);
	float gas2 = fbm(r * size * 1.3 + q.yx * warp * 2.5 + 9.0);
	// Fade out towards the edges, unevenly.
	float edge = 1.0 - smoothstep(0.25, 0.5, distance(uv, vec2(0.5)) + (q.x - 0.5) * 0.25);
	gas *= edge;
	gas2 *= edge;
	// Brighter towards the light.
	float glow = gas + density * 0.35 - distance(uv, light_origin) * 0.35;

	vec4 col = vec4(0.0);
	if (glow > 0.62) {
		col = colors[0];
	} else if (glow > 0.52) {
		col = colors[1];
	} else if (glow > 0.42) {
		col = colors[2];
	} else if (glow > 0.33 && dith) {
		col = colors[3];
	}
	if (gas2 + density * 0.2 > 0.63 && col.a > 0.0) {
		col = colors[4];
	}
	// Dust lanes cut dark streaks through the gas.
	float lane = abs(fbm(r * size * 0.8 + q * 1.5 + 3.0) - 0.5);
	if (col.a > 0.0 && lane < dust * 0.06) {
		col = colors[5];
	}
	// Stars: a few, twinkling on their own beat.
	vec2 cell = floor(uv * pixels / 6.0);
	float h = rand(cell * 0.37 + vec2(1.3, 7.1));
	vec2 spot = floor(vec2(rand(cell + 0.5), rand(cell + 1.5)) * 5.0);
	vec2 here = mod(floor(uv * pixels), 6.0);
	float twinkle = 0.5 + 0.5 * sin(t + h * 6.28318);
	if (h < stars * 0.12 * (0.4 + edge) && here == spot && twinkle > 0.25) {
		col = colors[6];
	}
	COLOR = col;
}
