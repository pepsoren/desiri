// Seen by nobody: the plain box behind the stones, which throws their shadow from a little further in.
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	if (IN_SHADOW_PASS) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(-normalize(INV_VIEW_MATRIX[2].xyz) * 0.09, 0.0)).xyz;
	}
}
