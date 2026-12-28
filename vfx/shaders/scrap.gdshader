// Scrap metal: plates, bolts, bent bars, shavings, and quills, all in one mesh (vfx/kit.gd _junk); an instance shows one of them.
// Thrown once, it flies, falls, bounces and lies there; or it is held somewhere and said again every frame.
//   columns  3: from     0: velocity, or held: x, y, z of its turn (a quaternion, w positive)
//            1: size, spin (rad/s), height of the floor     2: pull down, which one + drag / 20, how much light runs along its edges
//   custom: born, seconds, seed, 0 thrown or 1 held
shader_type spatial;
render_mode unshaded, shadows_disabled, skip_vertex_transform, cull_disabled;
#include "ink.gdshaderinc"

varying flat vec3 tint;
varying flat float wake;
varying float raw; // the cut root of a quill
varying flat float quill;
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
	float which = floor(m.y), drag = fract(m.y) * 20.0;
	vec3 at = from;
	mat3 r;
	float left = 1.0;
	if (INSTANCE_CUSTOM.w > 0.5) {
		float w = sqrt(max(0.0, 1.0 - dot(vel, vel)));
		float half_ = acos(clamp(w, -1.0, 1.0));
		r = turn(length(vel) > 0.0001 ? normalize(vel) : vec3(0.0, 1.0, 0.0), half_ * 2.0);
	} else {
		float rest = s.z + s.x * 0.06;
		float drop = max(from.y - rest, 0.0);
		float t1 = (vel.y + sqrt(max(vel.y * vel.y + 2.0 * m.x * drop, 0.0))) / max(m.x, 0.01);
		float v2 = (m.x * t1 - vel.y) * 0.34, t2 = 2.0 * v2 / max(m.x, 0.01); // iron rings and jumps again
		float a = min(age, t1), b = clamp(age - t1, 0.0, t2);
		float t = a + b * 0.45;
		at = from + vec3(vel.x, 0.0, vel.z) * (drag > 0.05 ? (1.0 - exp(-drag * t)) / drag : t);
		at.y = age < t1 ? from.y + vel.y * a - 0.5 * m.x * a * a : rest + v2 * b - 0.5 * m.x * b * b;
		vec3 axis = normalize(vec3(sin(seed * 41.0), cos(seed * 57.0) * 0.6, sin(seed * 23.0 + 1.0)));
		r = turn(axis, seed * 6.28 + s.y * (a + b * 0.6));
		left = 1.0 - smoothstep(0.75, 1.0, age / life);
		if (age < 0.0 || age >= life) {
			left = 0.0;
			at = vec3(0.0, -9999.0, 0.0);
		}
	}
	float size = min(s.x, distance(at, CAMERA_POSITION_WORLD) * 0.30) * left; // nothing before the eye fills the view
	if (abs(UV.x - which) > 0.5) {
		size = 0.0;
	}
	at += r * VERTEX * size;
	wpos = at;
	wnrm = normalize(r * NORMAL);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(wnrm, 0.0)).xyz;
	tint = COLOR.rgb;
	wake = m.z;
	raw = UV.y;
	quill = step(3.5, which);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
	n = dot(n, eye) < 0.0 ? -n : n;
	float l = dot(n, normalize(vec3(-0.55, 0.72, 0.32)));
	vec3 tint_ = raw > 0.5 ? vec3(0.115, 0.075, 0.085) : tint;
	vec3 lit = tint_ * (1.0 + 1.1 * step(0.70, l) * (1.0 - quill)); // a plate that catches the sky is a hard bright patch
	vec3 dark = tint_ * mix(vec3(0.30, 0.36, 0.44), vec3(0.60, 0.68, 0.78), quill); // horn lets some through
	vec3 col = mix(dark, lit, step(0.05, l));
	float edge = 1.0 - dot(n, eye);
	vec3 mint = vec3(0.212, 0.871, 0.552);
	col = mix(col, tone(mint, 1.0, step(0.75, wake)), step(1.02 - wake * 0.42, edge) * step(0.02, wake));
	ALBEDO = col;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
