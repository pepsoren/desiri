// Every line through the air, in one draw: tracers, beams, tethers, streaks. A flat strip turned to the eye.
//   columns  3: from     0: to     1: width (m) at the start, at the end, seconds it takes to run out along itself
//            2: wave (m), speed its pattern runs (m/s), style (0 torn streak, 1 solid cord, 2 dashes, 3 flame,
//               4 flame that leaves one's own eyes: its pattern keeps its size on the screen, 5 solid and whole however near,
//               6 a blade cut into the air: thin behind, broad before its point, pale along its upper edge, dark along
//               its lower one, 7 a gust: air driven along, moss with a linen core, as wide as it is told whichever way it
//               points, 8 the same but blunt in front: what a fist pushes. All three thin out from behind; for one that is said again every frame speed is how far, 0..1;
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
varying flat float upper; // which side of it is up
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
	upper = dot(cross(to - from, CAMERA_POSITION_WORLD - from), vec3(0.30, 1.0, 0.20)) < 0.0 ? -1.0 : 1.0;
	float loose = m.x * sin(u * 3.1416);
	at += side * loose * sin(u * len * 1.7 + t * 9.0) + out_ * loose * cos(u * len * 1.3 + t * 7.0);
	float wide = mix(w.x, w.y, u);
	if (m.z > 5.5 && m.z < 6.5) { // a blade that points at the eye is a needle, not a leaf
		wide *= mix(0.22, 1.0, smoothstep(0.04, 0.45, length(cross(way, normalize(CAMERA_POSITION_WORLD - at)))));
	}
	wide = max(wide, distance(at, CAMERA_POSITION_WORLD) * 0.0011); // never thinner than a pixel or so
	wide = min(wide, distance(at, CAMERA_POSITION_WORLD) * (m.z > 1.5 && m.z < 2.5 ? 0.035 : m.z > 6.5 ? 0.45 : 0.16)); // nor in one's face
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
	vec3 linen = vec3(0.0);
	float pale = 0.0;
	if (what.w > 6.5) {
		float gone = max(smoothstep(0.25, 1.0, what.x), more.y);
		float s = (along - gone) / max(1.0 - gone, 0.001);
		float n2 = texture(noise_tex, vec2(place.x * 0.07 + what.z * 5.1 - drawn(now) * 0.4, place.y * 0.42 + what.z * 3.7)).g;
		float shape = min(max(s, 0.0) * max(5.0, more.x * 1.6), 1.0) * (what.w > 7.5 ? 1.0 - 0.5 * pow(max(s, 0.0), 8.0) : min(max(1.0 - s, 0.0) * 3.0, 1.0));
		v = s < 0.0 ? -1.0 : shape * (1.0 - 0.55 * gone) - across - n2 * (0.30 + 0.9 * (1.0 - s) * (0.4 + gone));
		body = step(place.y * upper, 0.30 * shape) * step(-0.62 * shape, place.y * upper);
		body = place.y * upper < 0.0 ? body : 1.0; // olive only along its lower side
		heart = 0.0;
		pale = step(abs(place.y * upper - 0.10), 0.17 * shape * (1.0 - 0.5 * n2) * smoothstep(0.0, 0.5, s)) * step(0.01, what.y);
		linen = vec3(0.72, 0.80, 0.55) * (0.8 + 0.4 * what.y);
	} else if (what.w > 5.5) {
		float gone = max(smoothstep(0.22, 1.0, what.x), more.y);
		float s = (along - gone) / max(1.0 - gone, 0.001);
		float n2 = texture(noise_tex, vec2(place.x * 0.09 + what.z * 5.1, place.y * 0.55 + what.z * 3.7)).g;
		float shape = s < 0.74 ? min(s * 9.0, 1.0) * (0.20 + 0.80 * pow(max(s, 0.0) / 0.74, 1.8)) : pow(max(1.0 - s, 0.0) / 0.26, 1.15); // a shaft that opens into a blade
		v = shape * (1.0 - 0.60 * gone) - across - n2 * 0.75 * (1.0 - s) * (0.35 + gone); // behind it comes apart in strands
		v = s < 0.0 ? -1.0 : v;
		float up = place.y * upper;
		body = step(up, 0.0) * step(v, 0.42 * shape) > 0.5 ? 0.0 : 1.0;
		heart = 0.0;
		pale = step(0.12 * shape, up) * step(v, 0.24 * shape) * step(0.01, what.y);
		linen = vec3(0.74, 0.82, 0.57) * (0.8 + 0.4 * what.y);
	} else if (what.w < 0.5) {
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
	vec3 col = tone(tint, body, heart);
	if (what.w > 5.5 && what.y > 0.01) { // driven air is made of strands: some lie in the shade of others
		float strand = texture(noise_tex, vec2(place.x * 0.045 + what.z * 2.3 - drawn(now) * 0.25, place.y * 0.62 + what.z * 6.1)).g;
		col *= strand > 0.56 ? 0.58 : strand < 0.40 ? 1.22 : 1.0;
	}
	ALBEDO = mix(col, linen, pale);
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
