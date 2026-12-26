// The hard edge of an area that follows walls: a band on the floor or a low fence standing on it.
//   mesh: UV.x metres along it, UV.y 0 outside or below .. 1 inside or above
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform float rise = 0.0; // 0 a line on the floor, 1 flames standing on it
uniform float beat = 0.0; // 0..1: flares up

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, vec2(UV.x * 0.16 + drawn(now) * 0.03, UV.y * 0.07 - drawn(now) * 0.5 * rise)).g;
	float v;
	if (rise < 0.5) {
		v = 0.86 - UV.y * 0.75 - n * 0.55;
	} else {
		v = mix(0.12, 0.42, beat) + (n - 0.40) * 1.3 - UV.y * 0.95;
		v = max(v, 0.16 - UV.y * 2.2);
	}
	if (v <= 0.0) {
		discard;
	}
	ALBEDO = tone(tint.rgb, step(0.10, v), step(0.70 - 0.20 * beat, v) * rise);
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
