// The walk: the dark that goes with Lejen. His own shape once more, a hand wider and drawn out upwards, seen only where it
// stands out past him, torn into licks that climb. See vfx/show_lejen.gd.
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_front, blend_mix;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.11, 0.10, 0.15, 1.0);
uniform float there = 0.0; // 0 none of it .. 1 all
uniform vec3 at = vec3(0.0); // where he stands
uniform float wide = 1.0; // wider for one far off

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// by where it is and not by its normal, or his hard edges would come apart
	vec3 off = w - at;
	float up = clamp(off.y / 1.8, 0.0, 1.0);
	float n = texture(noise_tex, vec2(atan(off.z, off.x) * 0.32, off.y * 0.22 - drawn(now) * 0.55)).r;
	vec3 out_ = vec3(off.x, 0.0, off.z) / max(length(off.xz), 0.06);
	w += (out_ * (0.03 + 0.10 * n) + vec3(0.0, (0.02 + 0.13 * n) * up, 0.0)) * there * wide;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	// and always behind him, whatever of him is thin or open: only round him it is to be seen
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	vec4 far = PROJECTION_MATRIX * vec4(v.xyz + normalize(v.xyz) * 0.55, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	POSITION.z = far.z / far.w * POSITION.w;
}

void fragment() {
	float n = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.9, wpos.y * 0.5 - drawn(now) * 0.8)).r;
	float v = n - mix(1.05, 0.36, there);
	if (v <= 0.0) {
		discard;
	}
	ALBEDO = tint.rgb * mix(1.7, 0.8, step(0.07, v)); // a paler torn edge, so that it is drawn and not a hole
	ALPHA = cover(v) * mix(0.34, 0.66, step(0.06, v));
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
