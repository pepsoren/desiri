// Shared by every effect: time, the pictures, three hard tones and the edge of a cut.
#include "res://desiri_look/shaders/common.gdshaderinc"

global uniform float vfx_now; // seconds, set by kit.gd
#define now vfx_now
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

// Drawn animation holds each drawing for a moment: noise moves twelve times a second, not every frame.
float drawn(float t) {
	return floor(t * 12.0) / 12.0;
}

// The colour, its pale heart and its dark edge. The edge leans to violet, so it is never plain black.
vec3 tone(vec3 c, float body, float heart) {
	vec3 deep = c * c * 0.30 + c * 0.05 + vec3(0.012, 0.006, 0.03);
	vec3 pale = mix(c, vec3(1.0), 0.78) * 1.35;
	vec3 col = mix(deep, c, body);
	return mix(col, pale, heart);
}

// How much of a pixel is inside the cut at v = 0, for MSAA to smooth.
float cover(float v) {
	return clamp(v / max(fwidth(v), 0.0001) + 0.5, 0.0, 1.0);
}

vec4 air(vec3 wpos, vec3 cam) {
	vec4 f = air_fog(wpos, cam);
	return vec4(f.rgb, f.a * 0.35); // effects cut through the fog
}
