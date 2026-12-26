// The second half: the figure's outline, everywhere the first half was not.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_not_equal, 2;

uniform vec4 tint : source_color = vec4(1.0);
uniform float width_px = 3.6; // at 1080p

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 d = (PROJECTION_MATRIX * vec4(normalize(mat3(MODELVIEW_MATRIX) * NORMAL), 0.0)).xy * VIEWPORT_SIZE;
	d = length(d) > 0.0001 ? normalize(d) : vec2(0.0);
	clip.xy += d * width_px * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE * 2.0 * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = 1.0;
}
