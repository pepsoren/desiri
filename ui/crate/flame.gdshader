shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float much = 0.0;
varying vec2 u;

void vertex() {
	u = UV * 2.0 - 1.0;
	u.y = -u.y;
	vec4 p = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	p.xy += VERTEX.xy;
	POSITION = PROJECTION_MATRIX * p;
}

void fragment() {
	float y = u.y * 0.5 + 0.5;
	vec2 q = u;
	q.x += sin(TIME * 9.0 + y * 5.0) * 0.10 * y;
	float wide = 0.62 * sqrt(max(y, 0.0)) * (1.0 - y) * 2.1;
	float d = abs(q.x) / max(wide, 0.001);
	ALBEDO = mix(vec3(0.93, 1.0, 0.96), vec3(0.25, 0.95, 0.55), step(0.52, d + y * 0.35));
	ALPHA = step(d, 1.0) * step(0.02, y) * step(y, 0.98) * step(0.15, much) * min(much * 1.2, 1.0);
}
