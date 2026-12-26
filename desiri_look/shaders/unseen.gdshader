// Someone unseen: nearly nothing in the middle, a thin light at the edges. `ripple` runs bands up it, the
// shimmer an enemy catches sight of up close.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float body = 0.05;
uniform float edge = 0.35;
uniform float ripple = 0.0;

varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float side = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float band = mix(1.0, smoothstep(-0.2, 1.0, sin(height * 17.0 - TIME * 6.0)), ripple);
	ALBEDO = tint.rgb;
	ALPHA = (body + edge * side * side * side) * band;
}
