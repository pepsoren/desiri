// The glow shader for what hangs on a cloth pulled behind an airship.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"
#include "tow.gdshaderinc"

uniform float energy = 2.0;
uniform float fog_scale = 0.35;

varying vec3 wpos;

void vertex() {
	VERTEX = towed(VERTEX);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * energy;
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = vec4(f.rgb, f.a * fog_scale);
}
