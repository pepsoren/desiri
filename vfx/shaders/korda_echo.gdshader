shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque;
// Korda's echo of somebody: their own body, still, in near black with magenta lines. See abilities/korda_view.gd.

uniform vec3 line_color : source_color = vec3(1.0, 0.184, 0.69);
uniform vec3 dark : source_color = vec3(0.075, 0.04, 0.055);
uniform float fade : hint_range(0.0, 1.0) = 0.0; // gone from the top down
uniform float foot = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float y = at.y - foot;
	if (y > 2.3 * (1.0 - fade)) {
		discard;
	}
	// thin lines round them, creeping up as tape would, and a hard rim
	float line = step(0.87, fract(y * 9.0 - TIME * 0.7));
	float rim = step(0.74, 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0));
	ALBEDO = mix(dark, line_color, max(line, rim));
}
