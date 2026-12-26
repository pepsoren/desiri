// Low rags of mist sliding over the floor, and smoke standing far off over the ruins. Flat shapes with a cut
// edge in the colour of the air, a few of them, thin enough to see through.
//   custom: seed, metres wide, metres high, kind (0 a rag that wanders, 1 a column that rises)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
#include "ink.gdshaderinc"

varying flat vec4 what;
varying vec2 at_;
varying vec3 wpos;
varying flat float seen;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	what = INSTANCE_CUSTOM;
	float t = now;
	if (what.w < 0.5) {
		at.x += mod(t * mix(0.25, 0.5, what.x) + what.x * 24.0, 24.0) - 12.0;
		at.z += sin(t * 0.09 + what.x * 40.0) * 1.6;
	}
	vec3 to = CAMERA_POSITION_WORLD - at;
	float life = what.w < 0.5 ? sin(3.1416 * fract((t * mix(0.25, 0.5, what.x) + what.x * 24.0) / 24.0)) : 1.0;
	seen = life * smoothstep(3.0, 8.0, length(to.xz));
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	at += right * VERTEX.x * what.y * 0.5 + vec3(0.0, 1.0, 0.0) * (UV.y < 0.5 ? what.z : 0.0);
	wpos = at;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	at_ = vec2(VERTEX.x * 0.0 + UV.x, 1.0 - UV.y);
}

void fragment() {
	float v;
	float up = at_.y;
	float x = at_.x * 2.0 - 1.0;
	if (what.w < 0.5) {
		float n = texture(noise_tex, vec2(at_.x * 0.55 + what.x * 7.0 - now * 0.012, up * 0.12 + what.x * 3.0)).r;
		v = n * 1.25 - 0.30 - abs(x) * 0.55 - up * 0.75;
	} else {
		float lean = up * up * 0.45;
		float w = mix(0.16, 0.62, up);
		float n = texture(noise_tex, vec2((at_.x - lean) * 0.35 + what.x, up * 0.55 - now * 0.010 + what.x * 3.0)).r;
		v = 1.0 - abs(x + 0.5 - lean) / w * 0.8 - n * 0.95 - smoothstep(0.55, 1.0, up) * 0.6;
	}
	float a = cover(v) * step(0.0, v);
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	float light = step(0.16, v);
	if (what.w < 0.5) {
		ALBEDO = mix(fog_far_col.rgb, fog_far_col.rgb * 1.45, light);
		ALPHA = a * seen * mix(0.10, 0.17, light);
	} else {
		ALBEDO = mix(f.rgb * 0.80, f.rgb * 0.92, light);
		ALPHA = a * 0.75;
	}
	if (ALPHA < 0.004) {
		discard;
	}
}
