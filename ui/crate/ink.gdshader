shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The ink line: the same thing once more, inside out, pushed out by as much on the screen everywhere.
#include "res://ui/crate/noise.gdshaderinc"
uniform float wide = 2.2; // at 1080 lines
uniform vec3 ink : source_color = vec3(0.027, 0.071, 0.082);

void vertex() {
	if (IN_SHADOW_PASS) {
		POSITION = vec4(0.0);
	} else {
		vec4 c = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
		vec2 d = (PROJECTION_MATRIX * vec4(normalize(mat3(MODELVIEW_MATRIX) * TANGENT), 0.0)).xy * VIEWPORT_SIZE;
		d = length(d) > 0.0001 ? normalize(d) : vec2(0.0);
		float j = noise2(VERTEX.xy * 0.9 + VERTEX.z * 0.37).g;
		c.xy += d * wide * VIEWPORT_SIZE.y / 1080.0 * (0.55 + 0.9 * clamp((j - 0.3) * 2.0, 0.0, 1.0)) / VIEWPORT_SIZE * 2.0 * c.w;
		POSITION = c;
	}
}

void fragment() {
	ALBEDO = ink;
}
