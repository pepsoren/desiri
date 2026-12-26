// Working old tech. The only thing that shines; amber is the cart's alone.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"

uniform vec4 glow : source_color = vec4(1.0, 0.7, 0.25, 1.0);
uniform float energy = 2.2;
uniform float fog_scale = 0.45;
uniform float pulse = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = glow.rgb * COLOR.rgb * energy * (1.0 + pulse * sin(TIME * 2.3 + wpos.x * 3.0));
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = vec4(f.rgb, f.a * fog_scale);
}
