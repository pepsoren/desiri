shader_type spatial;
render_mode cull_disabled;

uniform vec3 color : source_color = vec3(0.55);
uniform float grid = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 c = color;
	if (world_normal.y > 0.5) {
		vec2 cell = world_pos.xz / 2.0;
		vec2 d = abs(fract(cell - 0.5) - 0.5) / fwidth(cell);
		float line = 1.0 - clamp(min(d.x, d.y) - 0.3, 0.0, 1.0);
		c *= 1.0 - 0.3 * line * grid;
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
