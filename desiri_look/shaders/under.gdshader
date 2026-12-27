// The soft shadow on the ground right under someone. A box round the feet: what is seen through it is darkened by how near it is to them.
shader_type spatial;
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.16, 0.20, 0.33, 1.0);
instance uniform float wide = 0.75; // metres from the middle to where it ends

void fragment() {
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth, SCREEN_UV, 0.0).r, 1.0);
	vec3 off = (INV_VIEW_MATRIX * vec4(p.xyz / p.w, 1.0)).xyz - NODE_POSITION_WORLD;
	float r = clamp(1.0 - length(off.xz) / wide, 0.0, 1.0);
	float a = r * r * (3.0 - 2.0 * r) * smoothstep(0.14, 0.03, off.y) * smoothstep(-1.7, -0.1, off.y); // under a jump it stays on the ground and fades
	a *= 1.0 - smoothstep(38.0, 50.0, distance(NODE_POSITION_WORLD, CAMERA_POSITION_WORLD));
	ALBEDO = mix(vec3(1.0), ink.rgb, a);
}
