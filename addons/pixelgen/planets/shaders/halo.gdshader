shader_type canvas_item;
render_mode blend_mix;
// Atmosphere halo for any planet: a glow around the disc and a thin bright rim
// on the lit edge. Drawn on top, on a layer bigger than the planet
// (planet_scale = layer size / planet size). Not animated.

uniform float pixels : hint_range(10, 1000) = 130.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform bool should_dither = true;
uniform float planet_scale = 1.3;
uniform float halo_width : hint_range(0.02, 0.15) = 0.08;
uniform float rim_width : hint_range(0.0, 0.08) = 0.035;
uniform float night_fade : hint_range(0.0, 1.0) = 0.7;
// 0: rim, 1: inner glow, 2: outer glow
uniform vec4 colors[3] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale + 0.5;
	float d = distance(p, vec2(0.5));
	// 1 on the lit side, falling off towards the night side.
	float lit = 1.0 - smoothstep(0.25, 0.95, distance(p, light_origin)) * night_fade;
	vec4 col = vec4(0.0);
	if (d >= 0.5 && d < 0.5 + halo_width) {
		float f = 1.0 - (d - 0.5) / halo_width; // 1 at the surface, 0 at the edge
		float strength = f * lit;
		if (strength > 0.62) {
			col = colors[1];
		} else if (strength > 0.38) {
			col = colors[2];
		} else if (strength > 0.18 && dith) {
			col = colors[2];
		}
	} else if (d < 0.5 && d > 0.5 - rim_width && lit > 0.75) {
		col = colors[0];
		col.a *= 0.75;
	}
	COLOR = col;
}
