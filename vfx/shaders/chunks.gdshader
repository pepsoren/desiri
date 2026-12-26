// Every flying lump: rock, metal, glass. Thrown once, it falls, meets the floor, lies there and sinks away.
//   columns  3: from     0: velocity     1: size, spin (rad/s), height of the floor     2: pull down, thinness (1 round), glow
//   custom: born, seconds, seed, unused
shader_type spatial;
render_mode unshaded, shadows_disabled, skip_vertex_transform;
#include "ink.gdshaderinc"

varying flat vec3 tint;
varying flat float glow;
varying vec3 wpos;
varying vec3 wnrm;

mat3 turn(vec3 a, float r) {
	float c = cos(r), s = sin(r), k = 1.0 - c;
	return mat3(vec3(c + a.x * a.x * k, a.y * a.x * k + a.z * s, a.z * a.x * k - a.y * s),
		vec3(a.x * a.y * k - a.z * s, c + a.y * a.y * k, a.z * a.y * k + a.x * s),
		vec3(a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, c + a.z * a.z * k));
}

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz, vel = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, m = MODEL_MATRIX[2].xyz;
	float age = now - INSTANCE_CUSTOM.x, life = max(INSTANCE_CUSTOM.y, 0.001), seed = INSTANCE_CUSTOM.z;
	float rest = s.z + s.x * 0.22;
	// when it first meets the floor, then one low hop
	float drop = max(from.y - rest, 0.0);
	float t1 = (vel.y + sqrt(max(vel.y * vel.y + 2.0 * m.x * drop, 0.0))) / max(m.x, 0.01);
	float v2 = (m.x * t1 - vel.y) * 0.28, t2 = 2.0 * v2 / max(m.x, 0.01);
	float a = min(age, t1), b = clamp(age - t1, 0.0, t2);
	vec3 at = from + vec3(vel.x, 0.0, vel.z) * (a + b * 0.35);
	at.y = age < t1 ? from.y + vel.y * a - 0.5 * m.x * a * a : rest + v2 * b - 0.5 * m.x * b * b;
	vec3 axis = normalize(vec3(sin(seed * 41.0), cos(seed * 57.0), sin(seed * 23.0 + 1.0)));
	mat3 r = turn(axis, seed * 6.28 + s.y * (a + b * 0.5));
	vec3 squash = vec3(1.0, m.y, 0.7 + 0.5 * fract(seed * 7.7));
	float left = 1.0 - smoothstep(0.72, 1.0, age / life);
	at.y -= (1.0 - left) * s.x * 0.5;
	at += r * (VERTEX * squash) * s.x * left;
	if (age < 0.0 || age >= life) {
		at = vec3(0.0, -9999.0, 0.0);
	}
	wpos = at;
	wnrm = normalize(r * (NORMAL / squash));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(wnrm, 0.0)).xyz;
	tint = COLOR.rgb;
	glow = m.z;
}

void fragment() {
	float l = dot(normalize(wnrm), normalize(vec3(-0.55, 0.72, 0.32)));
	vec3 lit = tint * (0.95 + 0.35 * step(0.72, l));
	vec3 dark = tint * vec3(0.30, 0.34, 0.46);
	ALBEDO = mix(mix(dark, lit, step(0.08, l)), tone(tint, 1.0, step(0.2, l)), glow);
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
