// Laid over a figure for a moment: a blow (torn patches that shrink), someone just back (bands rising), or a
// person falling apart (they are eaten away and the edge burns).
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform float kind = 0.0; // 0 blow, 1 protected
uniform float age = 0.0;
uniform float foot = 0.0;
uniform float big = 1.0; // of a blow: how much of them it covers

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.006;
}

void fragment() {
	float n = texture(noise_tex, wpos.xy * 0.55 + wpos.z * 0.4).r;
	float v;
	if (kind < 0.5) {
		v = mix(0.42, 0.95, big) - age * 1.1 - n * 0.75;
	} else {
		float up = fract((wpos.y - foot) * 0.9 - now * 0.55 + n * 0.10);
		v = (0.13 - abs(up - 0.5)) * 4.0 * (1.0 - age);
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		v = max(v, (rim - 0.62) * 2.0 * (1.0 - age));
	}
	if (v <= 0.0) {
		discard;
	}
	ALBEDO = tone(tint.rgb, 1.0, step(0.30, v) * (kind < 0.5 ? 0.9 : 0.4));
	ALPHA = kind < 0.5 ? 0.95 : 0.85;
}
