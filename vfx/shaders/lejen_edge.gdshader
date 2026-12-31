// The walk, laid over Lejen's figure: the dark of vfx/shaders/lejen_shade.gdshader eating in from his edges, and the dust of the road that has
// climbed his legs. Dry and flat: nothing of it shines. See vfx/show_lejen.gd.
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.11, 0.10, 0.15, 1.0);
uniform vec4 dirt : source_color = vec4(0.65, 0.62, 0.50, 1.0);
uniform float there = 0.0; // 0 none of it .. 1 all
uniform float foot = 0.0;
uniform float dusty = 0.62; // metres it has climbed
uniform float wide = 1.0; // the edge, wider for one far off

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.005;
}

void fragment() {
	float n = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y - drawn(now) * 0.35) * 0.62).r;
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = rim - mix(1.15, 0.50 - 0.20 * wide, there) - n * 0.24;
	float dust = (dusty * there - (wpos.y - foot)) * 1.5 - n * 0.95;
	float v = max(edge, dust);
	if (v <= 0.0) {
		discard;
	}
	ALBEDO = edge > dust ? tint.rgb * mix(1.7, 1.0, step(0.05, v)) : dirt.rgb * (0.62 + 0.38 * step(0.18, v));
	ALPHA = cover(v) * 0.96;
}
