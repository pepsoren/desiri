// The ring Sunday holds up: a ball of sound. What shows is its outline and torn strokes going round it, cut
// hard, so that you see through nearly all of it. Shots that stop at it ring out from where they hit.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 crew : source_color = vec4(1.0);
uniform float there = 1.0; // 0 none .. 1 whole
uniform float from_inside = 0.0; // its owner sees far less of it
uniform vec4 hits[4]; // direction from the middle, when

varying vec3 local;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	local = normalize(VERTEX);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(local);
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	float face = abs(dot(normalize(wnrm), view));
	float a = atan(p.z, p.x) / 6.28318;
	float t = drawn(now);
	float n = texture(noise_tex, vec2(a * 2.0 + t * 0.10, p.y * 0.55)).g;
	float m = texture(noise_tex, vec2(a * 3.0 - t * 0.07 + 0.4, p.y * 0.4 + 0.3)).g;
	float outline = 1.0 - smoothstep(0.0, 1.0, face / 0.20);
	// strokes in three belts, thicker toward the floor
	float belt = abs(fract(p.y * 3.2 + 0.18) - 0.5) * 2.0;
	float v = (n - 0.80) * 3.2 - belt * 0.55 + (1.0 - abs(p.y)) * 0.10;
	v = max(v, outline * 1.1 - 0.45 - m * 0.45);
	float low = 1.0 - smoothstep(0.0, 0.03, abs(p.y + 0.19)); // where it stands on the floor
	v = max(v, low * 0.8 - m * 0.45);
	vec3 middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; // whoever stands in it sees as little of it as its owner
	float in_it = max(from_inside, step(distance(CAMERA_POSITION_WORLD, middle), distance(wpos, middle)));
	v = mix(v, max((n - 0.93) * 3.0 - belt * 0.8, low * 0.7 - m * 0.45), in_it);
	float away = distance(wpos, CAMERA_POSITION_WORLD); // the nearer, the less of it
	v -= 1.0 - smoothstep(1.2, 3.2, away) + 0.14 * (1.0 - smoothstep(4.0, 10.0, away)) * (1.0 - outline);
	float heart = step(0.42, v);
	float ring = 0.0;
	for (int i = 0; i < 4; i++) {
		float since = now - hits[i].w;
		if (since >= 0.0 && since < 0.42) {
			float f = since / 0.42;
			float d = acos(clamp(dot(p, hits[i].xyz), -1.0, 1.0));
			float far = mix(0.26, 0.10, in_it);
			float w = (0.024 * (1.0 - f) + 0.004) * mix(1.0, 0.4, in_it);
			float bite = step(f * 0.55, m + 0.15); // it breaks up as it runs out
			ring = max(ring, step(abs(d - 0.02 - sqrt(f) * far), w) * bite + step(abs(d - f * far * 0.5), w * 0.6) * bite + step(d, far * 0.30 * (1.0 - f * 3.0)));
		}
	}
	v = max(v, ring);
	v -= (1.0 - there) * (0.4 + m);
	if (v <= 0.0) {
		discard;
	}
	vec3 col = mix(tint.rgb, crew.rgb, clamp(step(0.35, outline) + low * 0.0, 0.0, 1.0) * step(ring, 0.5));
	ALBEDO = tone(col, step(0.06, v), max(heart * 0.6 * step(outline, 0.3), step(0.5, ring) * 0.9));
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
