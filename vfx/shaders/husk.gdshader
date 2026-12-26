// Someone who has just died: their own shape, darkened, eaten away from where they were hit.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "ink.gdshaderinc"

uniform vec4 base : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform vec4 burn : source_color = vec4(1.0);
uniform float age = 0.0;
uniform vec3 hit = vec3(0.0);

varying vec3 wpos;
varying vec3 wnrm;
varying float eaten;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	eaten = age * 1.75 - distance(at, hit) * 0.42;
	wpos = at;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = texture(noise_tex, wpos.xy * 0.62 + wpos.zz * vec2(0.47, 0.31)).r;
	float v = n * 0.75 + 0.02 - eaten;
	if (v <= 0.0) {
		discard;
	}
	float l = step(0.1, dot(normalize(wnrm), normalize(vec3(-0.55, 0.72, 0.32))));
	vec3 body = base.rgb * mix(vec3(0.20, 0.18, 0.30), vec3(0.62, 0.60, 0.72), l) * (1.0 - min(age * 1.2, 0.75));
	float edge = step(v, 0.13) * step(0.001, age);
	ALBEDO = mix(body, tone(burn.rgb, 1.0, step(v, 0.055)), edge);
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
