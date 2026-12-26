// People seen through walls, first half: marks the whole figure, and fills it with strokes where a wall hides it.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode write, compare_always, 2;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float hidden = step(0.35, v.z / v.w - VERTEX.z); // something stands this much nearer than they do
	float line = step(0.62, fract((FRAGCOORD.x + FRAGCOORD.y) * 0.085));
	ALBEDO = tint.rgb;
	ALPHA = max(hidden * (0.20 + 0.45 * line), 0.004);
}
