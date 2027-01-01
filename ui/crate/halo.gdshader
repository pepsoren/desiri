shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float much = 0.0;
uniform vec3 colour : source_color = vec3(0.553, 1.0, 0.69);
varying vec2 u;

void vertex() {
	u = UV * 2.0 - 1.0;
	vec4 p = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	p.xy += VERTEX.xy;
	p.z += 0.06;
	POSITION = PROJECTION_MATRIX * p;
}

void fragment() {
	float r = length(u);
	ALBEDO = colour * exp(-r * r * 5.0) * (1.0 - smoothstep(0.8, 1.0, r)) * much;
}
