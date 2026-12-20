shader_type canvas_item;
render_mode blend_mix;
// Aurora for any planet: glowing ribbons round both poles that ripple and
// shimmer, brightest on the night side. Drawn on top of the planet. The
// ripples go round once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float latitude : hint_range(0.3, 0.9) = 0.62;
uniform float height : hint_range(0.02, 0.2) = 0.08;
uniform float waves : hint_range(1.0, 8.0, 1.0) = 4.0;
uniform float day_fade : hint_range(0.0, 1.0) = 0.7;
// 0: bright, 1: mid, 2: faint
uniform vec4 colors[3] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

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
		n = vec3(n.x * c - n.y * s, n.x * s + n.y * c, n.z);
		float lon = atan(n.x, n.z);
		float lat = abs(n.y); // both poles
		// A ribbon whose edge ripples round the pole.
		float nw = floor(waves);
		float ripple = sin(lon * nw + t + seed) * 0.5 + sin(lon * nw * 2.0 - t * 2.0 + seed * 1.7) * 0.25;
		float base = latitude + ripple * height * 0.6;
		float k = (lat - base) / height; // 0 at the lower edge, 1 at the top
		float night = smoothstep(0.25, 0.7, distance(uv, light_origin));
		float strength = mix(1.0 - day_fade, 1.0, night);
		// Curtains: brighter streaks that drift along the ribbon.
		float curtain = 0.5 + 0.5 * sin(lon * nw * 3.0 - t * 3.0);
		if (k > 0.0 && k < 1.0) {
			// Bright at the lower edge, fading up into curtains.
			float v = (1.0 - k * 0.8) * (0.45 + 0.55 * curtain) * strength;
			if (v > 0.55) {
				col = colors[0];
			} else if (v > 0.3) {
				col = colors[1];
			} else if (v > 0.12 && dith) {
				col = colors[2];
			}
			col.a *= 0.9;
		}
	}
	COLOR = col;
}
