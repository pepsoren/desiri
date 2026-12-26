// Far ruins: flat silhouettes; only the fog shades them, so they stack in layers.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"

uniform vec4 base : source_color = vec4(0.04, 0.1, 0.12, 1.0);
uniform float fog_scale = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float b = brush(wpos * 0.045, wnrm);
	vec3 col = base.rgb * COLOR.rgb;
	col *= 1.0 + smoothstep(0.57, 0.59, b) * 0.5 - smoothstep(0.43, 0.41, b) * 0.3;
	col *= 1.0 + max(wnrm.y, 0.0) * 0.8 + max(wnrm.x, 0.0) * 0.25;
	ALBEDO = col;
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	// thicker toward the foot of each layer
	float foot = (1.0 - smoothstep(0.0, 14.0, wpos.y)) * 0.35;
	FOG = vec4(f.rgb, clamp(f.a * fog_scale + foot * f.a, 0.0, 0.97));
}
