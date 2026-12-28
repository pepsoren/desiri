// Every line through the air, in one draw: tracers, beams, tethers, streaks. A flat strip turned to the eye.
//   columns  3: from     0: to     1: width (m) at the start, at the end, seconds it takes to run out along itself
//            2: wave (m), speed its pattern runs (m/s), style (0 torn streak, 1 solid cord, 2 dashes, 3 flame,
//               4 flame that leaves one's own eyes: its pattern keeps its size on the screen, 5 solid and whole however near;
//               and 0 to 0.4 more: how far
//               it bends out sideways, flat, see bent() in kit.gd)
//   custom: born, seconds (0: until told otherwise), seed, part already eaten from the start (0..1)
//   colour alpha: heat
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, alpha_to_coverage;
#include "ink.gdshaderinc"

varying flat vec3 tint;
varying flat vec4 what; // age, heat, seed, style
varying flat vec4 more; // length, pattern speed, eaten, run
varying vec2 place; // metres along, -1..1 across
varying float along;
varying vec3 wpos;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz, to = MODEL_MATRIX[0].xyz, w = MODEL_MATRIX[1].xyz, m = MODEL_MATRIX[2].xyz;
	float age = now - INSTANCE_CUSTOM.x;
	float f = INSTANCE_CUSTOM.y > 0.0 ? age / INSTANCE_CUSTOM.y : 0.0;
	float u = VERTEX.x;
	float across_ = VERTEX.y;
	float len = distance(from, to);
	vec3 way = (to - from) / max(len, 0.001);
	vec3 at = mix(from, to, u);
	float bend = fract(m.z) * len;
	if (bend > 0.0) { // a piece of a ring
		vec3 aside = normalize(vec3(way.z, 0.0, -way.x) + vec3(0.00001, 0.0, 0.0));
		at += aside * bend * 4.0 * u * (1.0 - u);
		way = normalize(way + aside * fract(m.z) * 4.0 * (1.0 - 2.0 * u));
	}
	vec3 side = cross(way, CAMERA_POSITION_WORLD - at);
	side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	vec3 out_ = cross(side, way);
	float t = drawn(now) + INSTANCE_CUSTOM.z * 9.0;
	float loose = m.x * sin(u * 3.1416);
	at += side * loose * sin(u * len * 1.7 + t * 9.0) + out_ * loose * cos(u * len * 1.3 + t * 7.0);
	float wide = mix(w.x, w.y, u);
	wide = max(wide, distance(at, CAMERA_POSITION_WORLD) * 0.0011); // never thinner than a pixel or so
	wide = min(wide, distance(at, CAMERA_POSITION_WORLD) * (m.z > 1.5 && m.z < 2.5 ? 0.035 : 0.16)); // nor in one's face
	at += side * across_ * wide * 0.5;
	if (f < 0.0 || f >= 1.0 || len < 0.01) {
		at = vec3(0.0, -9999.0, 0.0);
	}
	wpos = at;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR.rgb;
	what = vec4(f, COLOR.a, INSTANCE_CUSTOM.z, floor(m.z));
	more = vec4(len, m.y, INSTANCE_CUSTOM.w, w.z > 0.0 ? clamp(age / w.z, 0.0, 1.0) : 1.0);
	place = vec2(u * len, across_);
	along = u;
}

void fragment() {
	float across = abs(place.y);
	float far = what.w > 3.5 ? log2(distance(wpos, CAMERA_POSITION_WORLD) + 0.05) * 1.6 + 8.0 : place.x;
	vec2 p = vec2(far * 0.16 - drawn(now) * more.y * 0.16 + what.z * 5.1, place.y * 0.11 + what.z * 3.7);
	float n = texture(noise_tex, p).g;
	float ends = min(place.x, more.x - place.x);
	float v, body, heart;
	if (what.w < 0.5) {
		float taper = min(1.0, pow(ends / max(more.x * 0.5, 0.01), 0.55) * 1.25 + 0.05);
		float gone = smoothstep(0.12, 1.0, what.x) * (0.35 + n * 0.9);
		v = taper - across - n * 0.36 - gone;
		body = step(0.16, v);
		heart = step(across + n * 0.22 + gone, what.y * 0.62 * taper);
	} else if (what.w < 1.5 || what.w > 4.5) {
		v = 1.0 - across - n * 0.22 - smoothstep(0.5, 1.0, what.x) * (0.3 + n);
		body = step(0.24, v);
		heart = step(1.0 - what.y * 0.72, v + 0.1) * step(0.01, what.y);
	} else if (what.w < 2.5) {
		float dash = fract(place.x * 1.6 - now * more.y * 1.6);
		v = 1.02 - across - pow(abs(dash * 2.0 - 0.9), 2.2) * 1.25 - smoothstep(0.6, 1.0, what.x);
		body = step(0.18, v);
		heart = step(1.0 - what.y * 0.6, v);
	} else {
		float lick = texture(noise_tex, p * vec2(1.4, 1.0) + vec2(0.37, place.y * 0.05)).r;
		v = min(1.0, ends * 3.0 + 0.3) - across * (0.62 + lick * 1.1) - n * 0.14;
		body = step(0.20, v);
		heart = step(across, what.y * 0.50 - lick * 0.30);
	}
	if (what.w < 3.5) {
		v -= 1.0 - smoothstep(0.5, 1.7, distance(wpos, CAMERA_POSITION_WORLD)); // what passes the eye runs out to a point before it
	}
	if (along < more.z || along > more.w || v <= 0.0) {
		discard;
	}
	ALBEDO = tone(tint, body, heart);
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
