// Swept sheets: blows, waves, columns, gusts. The mesh brings the form; UV.x runs along it (0..1) and
// UV.y across it (0 behind, 1 the leading edge). Torn away from behind as it ages.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "ink.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 lip : source_color = vec4(0.0, 0.0, 0.0, 0.0); // colour of the leading edge, alpha its width
instance uniform float age = 0.0; // 0 whole .. 1 gone
instance uniform float heat = 0.5;
instance uniform vec2 tile = vec2(4.0, 1.0); // strokes along and across
instance uniform float run = 0.0; // how fast the strokes run along it
instance uniform float seed = 0.0;
instance uniform float full = 0.5; // how much of it is there at its best
instance uniform vec2 span = vec2(0.0, 1.0); // the stretch of UV.x that is drawn, thinned at both ends
instance uniform float comb = 0.0; // 1: tongues standing on the leading edge, for walls and columns
instance uniform float thin = 0.0; // 1: opens round the eye as it passes, so it never hides the fight; -1: one's own, stays whole however near

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * tile.x + drawn(now) * run + seed * 3.3, UV.y * tile.y * 0.25 + seed * 5.7);
	float n = texture(noise_tex, p).g * 0.7 + texture(noise_tex, p * vec2(2.0, 1.0) + 0.31).r * 0.3;
	float s = (UV.x - span.x) / max(span.y - span.x, 0.001);
	float ends = span.x <= 0.0 && span.y >= 1.0 ? 1.0 : clamp(min(s, 1.0 - s) * 5.0, 0.0, 1.0) * step(0.0, s) * step(s, 1.0);
	float need = 1.0 - full;
	float close = thin * (1.0 - smoothstep(2.5, 7.0, distance(wpos, CAMERA_POSITION_WORLD)));
	float v = UV.y * 0.75 + ends * 0.25 - need * (0.35 + n * 0.65) - smoothstep(0.0, 1.0, age) * (0.4 + n * 0.6);
	if (span.x != 0.0 || span.y != 1.0) { // a stroke: widest in its middle, running to a point at both ends
		v = min(v, (UV.y - 1.0 + 0.97 * pow(max(sin(3.1416 * clamp(s, 0.0, 1.0)), 0.0), 0.75)) * 1.4 - n * 0.12);
	}
	float on_lip = step(1.0 - lip.a, UV.y) * step(0.001, lip.a);
	float up = 1.0 - UV.y;
	if (comb > 0.5) { // tongues: pointed, each of its own height, bent by the wind, three sizes over each other
		float t = drawn(now) * 0.35 + seed;
		float sway = (texture(noise_tex, vec2(UV.x * tile.x * 0.5 + seed, up * 0.35 - t)).r - 0.5) * up * 1.5;
		float high = 0.0;
		for (int i = 0; i < 3; i++) {
			float many = floor(tile.x * (3.0 + float(i) * 3.0));
			float x = UV.x * many + sway * (1.0 + float(i) * 0.5) + float(i) * 0.37;
			float id = mod(floor(x), many);
			float r = fract(sin(id * 12.99 + float(i) * 4.7 + floor(seed * 50.0)) * 437.58);
			float point = 1.0 - abs(fract(x) * 2.0 - 1.0);
			high = max(high, pow(point, 0.8) * mix(0.35, 1.25, r) * (1.0 - float(i) * 0.22));
		}
		v = high * mix(0.55, 1.35, full) - up - smoothstep(0.0, 1.0, age) * (0.30 + n * 0.8) - (n - 0.5) * 0.22 + 0.05;
		v = min(v, 0.9);
	}
	v -= max(close, 0.0) * (0.3 + n * 0.8);
	v -= step(-0.5, thin) * (1.0 - smoothstep(1.4, 3.4, distance(wpos, CAMERA_POSITION_WORLD))) * (0.7 + n);
	v = max(v, on_lip * (0.9 - age * (0.9 + n * 0.5)) * step(0.05, ends));
	if (v <= 0.0) {
		discard;
	}
	vec3 col = tone(tint.rgb, step(0.09, v), step(1.0 - heat * 0.6 + age, v + 0.25 * UV.y));
	col = mix(col, tone(lip.rgb, 1.0, 0.0) * 1.15, on_lip);
	ALBEDO = col;
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
