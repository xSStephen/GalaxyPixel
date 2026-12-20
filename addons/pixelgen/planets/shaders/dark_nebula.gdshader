shader_type canvas_item;
render_mode blend_mix;
// Dark nebula: a cloud of dust so thick it shows as a black shape against the
// glowing gas behind it. Its edges facing the light are rimmed with brightness,
// and a few young stars shine through gaps. The gas drifts and the stars
// twinkle through one loop (time 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float glow : hint_range(0.0, 1.0) = 0.6;
uniform float dust : hint_range(0.3, 0.7) = 0.5;
uniform float drift : hint_range(0.0, 0.2) = 0.08;
uniform float stars : hint_range(0.0, 1.0) = 0.4;
// 0-2: glowing gas bright -> dim, 3: dark dust, 4: rim light, 5: stars
uniform vec4 colors[6] : source_color;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 sway = vec2(cos(t), sin(t)) * drift;
	float edge = 1.0 - smoothstep(0.3, 0.5, length(p) + (fbm(p * size + 2.0) - 0.5) * 0.2);
	vec4 col = vec4(0.0);

	// The glowing gas behind.
	float gas = fbm(p * size + sway * size) * edge + glow * 0.25 - distance(uv, light_origin) * 0.3;
	if (gas > 0.55) {
		col = colors[0];
	} else if (gas > 0.42) {
		col = colors[1];
	} else if (gas > 0.3 || (gas > 0.22 && dith)) {
		col = colors[2];
	}
	// The dark cloud in front: a blob with a fingered edge, smaller than the gas.
	vec2 dp = p * 1.4;
	float shape = fbm(dp * size * 0.7 - sway * size * 0.5 + 6.0) - length(dp) * 1.7;
	if (shape > dust - 0.5) {
		col = colors[3];
		// Rim light on the side facing the light.
		vec2 to_light = normalize(light_origin - uv + vec2(0.0001));
		float ahead = fbm((dp + to_light * 0.04) * size * 0.7 - sway * size * 0.5 + 6.0) - length(dp + to_light * 0.04) * 1.7;
		if (ahead < dust - 0.5) {
			col = colors[4];
		}
	}
	// Young stars, a few, twinkling.
	vec2 cell = floor(uv * pixels / 6.0);
	float h = rand(cell * 0.43 + vec2(1.1, 4.7));
	if (h < stars * 0.12 && mod(floor(uv * pixels), 6.0) == vec2(3.0) && sin(t + h * 70.0) > -0.2) {
		col = colors[5];
	}
	COLOR = col;
}
