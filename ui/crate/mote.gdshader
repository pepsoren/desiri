shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Dust in the air.
uniform float much = 0.5;
varying float a;
varying vec2 u;

void vertex() {
	vec3 p = VERTEX;
	float i = p.x * 13.0 + p.z * 7.0;
	p.x += sin(TIME * 0.21 + i) * 0.25;
	p.y = mod(p.y - TIME * 0.035 + i, 3.0);
	p.z += cos(TIME * 0.17 + i) * 0.2;
	a = 0.35 + 0.65 * abs(sin(TIME * 0.5 + i));
	u = UV;
	vec4 q = MODELVIEW_MATRIX * vec4(p, 1.0);
	POSITION = PROJECTION_MATRIX * q;
	float wide = VIEWPORT_SIZE.y / 1080.0 * (1.2 + 1.6 * fract(i)) * 7.0 / -q.z;
	POSITION.xy += UV * wide / VIEWPORT_SIZE * POSITION.w;
}

void fragment() {
	ALBEDO = vec3(0.95, 0.86, 0.68);
	ALPHA = a * much * 0.5 * step(length(u), 1.0);
}
