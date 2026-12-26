// The glow in the damp air round a lamp. Turned to the eye.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.56, 0.94, 0.78, 1.0);
uniform float strength = 0.34;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(CAMERA_POSITION_WORLD - mid);
	mid += to * 0.25; // before the lamp, so a wall behind does not cut it
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mid + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y), 1.0)).xyz;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 2.6) + 0.5 * pow(max(1.0 - d * 3.2, 0.0), 2.0);
	ALBEDO = tint.rgb * a * strength;
}
