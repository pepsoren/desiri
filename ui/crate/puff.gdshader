shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://ui/crate/noise.gdshaderinc"
varying vec2 u;
varying vec4 puff; // age 0..1, turn, seed

void vertex() {
	u = VERTEX.xy;
	puff = INSTANCE_CUSTOM;
	float s = sin(puff.y);
	float k = cos(puff.y);
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	at.xy += mat2(vec2(k, s), vec2(-s, k)) * VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float r = length(u);
	vec2 q = u * 0.17 + puff.z;
	float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * 1.5 + 0.3).g * 0.4;
	float h = 1.0 - r * r + (n - 0.5) * 1.5;
	float age = puff.x;
	float cut = 0.28 + age * age * 1.05;
	float a = smoothstep(cut, cut + 0.30, h);
	if (a < 0.01) {
		discard;
	}
	float up = smoothstep(0.02, 0.10, n - 0.5 + (h - cut) * 0.22 - 0.05);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.80, 1.12, up);
	ALPHA = a * COLOR.a * smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(0.72, 1.0, age));
}
