shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Its line: open cloth has no inside, so this lies a little behind it instead of inside out.
#include "res://ui/crate/noise.gdshaderinc"
#include "res://ui/crate/tarp.gdshaderinc"
uniform float wide = 2.4;
uniform vec3 ink : source_color = vec3(0.027, 0.071, 0.082);

void vertex() {
	if (IN_SHADOW_PASS) {
		POSITION = vec4(0.0);
	} else {
		ivec2 p = ivec2(VERTEX.xy + 0.5);
		vec3 v = point(p);
		vec4 c = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(v, 1.0));
		vec2 d = (PROJECTION_MATRIX * vec4(mat3(MODELVIEW_MATRIX) * normal_at(p), 0.0)).xy * VIEWPORT_SIZE;
		d = length(d) > 0.0001 ? normalize(d) : vec2(0.0);
		float j = noise2(v.xy * 0.9 + v.z * 0.37).g;
		c.xy += d * wide * VIEWPORT_SIZE.y / 1080.0 * (0.55 + 0.9 * clamp((j - 0.3) * 2.0, 0.0, 1.0)) / VIEWPORT_SIZE * 2.0 * c.w;
		c.z -= 0.0011 * c.w; // further away is less here
		POSITION = c;
	}
}

void fragment() {
	ALBEDO = ink;
}
