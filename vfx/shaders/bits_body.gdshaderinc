#include "ink.gdshaderinc"
uniform sampler2D shape_tex : filter_linear_mipmap, repeat_disable;

varying flat vec3 tint;
varying flat vec4 what; // age 0..1, heat, seed, cell
varying vec2 cell_uv;
varying vec3 wpos;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float f = age / max(INSTANCE_CUSTOM.y, 0.001);
	vec3 from = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, m = MODEL_MATRIX[2].xyz;
	float seed = fract(INSTANCE_CUSTOM.z);
	float ran = m.y > 0.01 ? (1.0 - exp(-m.y * age)) / m.y : age;
	vec3 at = from + v * ran - vec3(0.0, 0.5 * m.x * age * age, 0.0);
	vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
	float grow = 1.0 - pow(1.0 - clamp(f, 0.0, 1.0), 3.0);
	float size = mix(s.x, s.y, grow);
	size = min(size, distance(at, CAMERA_POSITION_WORLD) * (abs(floor(INSTANCE_CUSTOM.z) - 10.0) < 0.5 ? 0.11 : 0.36)); // nothing fills the screen, a cross least
	if (COLOR.a < 0.01) {
		size = min(size, distance(at, CAMERA_POSITION_WORLD) * 0.15); // nor does smoke stand before the crosshair
	}
	float long = max(s.z, 1.0);
	size = min(size, distance(at, CAMERA_POSITION_WORLD) * 0.5 / long); // nor a long one
	vec2 corner = VERTEX.xy;
	if (INSTANCE_CUSTOM.w > 1.5) {
		right = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, 1.0);
	} else if (INSTANCE_CUSTOM.w > 0.5) {
		vec3 way = v * exp(-m.y * age) - vec3(0.0, m.x * age, 0.0);
		way = length(way) > 0.001 ? normalize(way) : normalize(v + vec3(0.0, 0.0001, 0.0));
		vec3 side = cross(way, CAMERA_POSITION_WORLD - at);
		right = length(side) > 0.0001 ? normalize(side) : right;
		up = way;
	}
	if (INSTANCE_CUSTOM.w < 0.5 || INSTANCE_CUSTOM.w > 1.5) {
		float a = seed * 6.2832 * step(0.0, m.z) + abs(m.z) * age * (seed > 0.5 ? 1.0 : -1.0); // spin below zero: stays upright
		a *= step(0.0, m.z);
		corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * corner;
	}
	at += (right * corner.x + up * corner.y * long) * size * 0.5;
	if (f < 0.0 || f >= 1.0) {
		at = vec3(0.0, -9999.0, 0.0);
	}
	wpos = at;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR.rgb;
	what = vec4(f, COLOR.a, seed, floor(INSTANCE_CUSTOM.z));
	cell_uv = UV;
}

void fragment() {
	vec2 cell = vec2(mod(what.w, 4.0), floor(what.w * 0.25));
	vec2 tex = texture(shape_tex, (cell + clamp(cell_uv, 0.01, 0.99)) * 0.25).rg;
	float h = tex.r * 2.0 - 1.0;
	float n = texture(noise_tex, cell_uv * 0.42 + what.z * 7.3 + vec2(0.0, drawn(what.x) * 0.10)).r;
	float gone = smoothstep(0.30, 1.0, what.x);
	float v = h - gone * (abs(what.w - 10.0) < 0.5 ? 0.95 : 0.25 + n * 1.05); // a cross stays a cross as it goes
	if (v <= 0.0) {
		discard;
	}
	float body, heart;
	if (what.y < 0.01) { // smoke: a lit side and a dark side
		float l = tex.g + (n - 0.5) * 0.22;
		body = 0.42 + 0.34 * step(0.50, l) + 0.24 * step(0.70, l);
		heart = 0.0;
	} else {
		body = step(0.10, v);
		heart = step(mix(0.95, 0.16, what.y) + what.x * 0.9, h * 0.75 + n * 0.25);
	}
	ALBEDO = tone(tint, body, heart);
	ALPHA = cover(v);
#ifndef OVER
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
#endif
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
