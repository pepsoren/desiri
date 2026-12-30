// Danton and Valla: the hill's painted surfaces (map/hill/look/place.gdshaderinc), plus courses of stone, brick, slabs and tiles, and the dirt that runs down walls.
#include "res://desiri_look/shaders/common.gdshaderinc"

uniform vec4 shade : source_color = vec4(0.40, 0.48, 0.58, 1.0);
uniform float shade_energy = 1.38;
uniform float patch_amount = 0.11;
uniform float patch_scale = 0.07;
uniform float blot = 0.12;
uniform float moss = 0.0;
uniform float edge = 0.0; // worn, lighter edges
uniform vec4 moss_col : source_color = vec4(0.20, 0.27, 0.15, 1.0);
uniform float flake = 0.0; // plaster come away from the stones
uniform vec4 under : source_color = vec4(0.50, 0.40, 0.33, 1.0);
uniform float grain = 0.0; // wood
uniform float edge_jitter = 0.24;
uniform float glint = 0.0;
uniform float fog_scale = 1.0;
uniform float sway = 0.0;
uniform vec4 dye : source_color = vec4(1.0); // cloth in its half's colour
uniform vec4 dye_other : source_color = vec4(1.0); // the other half's, where the two meet
uniform float meet = 0.0; // over how many metres from the middle they do
uniform float two_tone = 0.0; // grass and earth in big soft patches
uniform vec4 tone : source_color = vec4(0.3, 0.27, 0.2, 1.0);

uniform vec2 course = vec2(0.0); // stones, bricks, slabs or tiles this big, metres; 0: none
uniform float bond = 0.5; // how far each row is shifted against the last
uniform float joint = 0.014; // how wide the joints are
uniform float joint_dark = 0.45;
uniform float each = 0.16; // how much one differs from the next
uniform float lost = 0.0; // how many are gone
uniform float course_far = 34.0; // beyond this only the colour is left
uniform float grime = 0.0; // rain and soot down a wall
uniform float growth = 0.0; // moss and short grass over a floor
uniform vec4 grown : source_color = vec4(0.27, 0.335, 0.21, 1.0);
uniform float strata = 0.0; // rock laid down in bands, askew as tools/valla/city.py tilts them
uniform vec4 seam_col : source_color = vec4(0.55, 0.42, 0.40, 1.0); // what the soft bands are tinted with
uniform float damp = 0.0; // puddles and dark patches on the ground
uniform vec4 brick : source_color = vec4(0.46, 0.27, 0.21, 1.0);

varying vec3 wpos;
varying vec3 wnrm;
varying float jit;
varying float open;
varying float sunny;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (sway > 0.0) {
		VERTEX.xz += vec2(sin(TIME * 0.9 + wpos.x * 0.6 + wpos.y), cos(TIME * 0.7 + wpos.z * 0.6)) * sway;
	}
}

void fragment() {
#ifdef LEAF
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz); // both sides are lit as the front
#endif
	vec3 n = normalize(wnrm);
	float b = brush(wpos * patch_scale, n);
	float fine = brush(wpos * patch_scale * 2.1 + vec3(4.1), n);
	jit = fine;
	vec3 dyed = meet > 0.0 ? mix(dye_other.rgb, dye.rgb, 0.5 + 0.5 * smoothstep(0.0, meet, abs(wpos.x))) : dye.rgb;
	vec3 col = COLOR.rgb * 1.6 * dyed;
	if (strata > 0.0) {
		float h = wpos.y + 0.030 * wpos.x - 0.022 * wpos.z + 0.40 * sin(wpos.x * 0.10 + wpos.z * 0.07) + 0.22 * sin(wpos.z * 0.21 - wpos.x * 0.06) + (fine - 0.5) * 0.55;
		float wide = texture(brush_tex, vec2(h * 0.037, 0.31)).r;
		float thin = texture(brush_tex, vec2(h * 0.17, 0.77)).g;
		float side = 1.0 - smoothstep(0.55, 0.85, abs(n.y));
		col = mix(col, col * seam_col.rgb * 2.0, smoothstep(0.50, 0.535, wide) * 0.75 * strata * mix(0.35, 1.0, side));
		col *= 1.0 + (smoothstep(0.55, 0.57, thin) * 0.16 - smoothstep(0.43, 0.41, thin) * 0.22) * strata * side;
		vec2 uv = abs(n.x) > abs(n.z) ? wpos.zy : wpos.xy;
		float run = texture(brush_tex, uv * vec2(0.11, 0.012) + vec2(0.71, 0.23)).r; // what rain has washed down
		col *= 1.0 - smoothstep(0.55, 0.60, run) * 0.20 * strata * side;
	}
	if (flake > 0.0) {
		vec2 uv = abs(n.x) > abs(n.z) ? wpos.zy : wpos.xy;
		float f = texture(brush_tex, uv * vec2(0.034, 0.042) + vec2(0.37, 0.11)).r + (texture(brush_tex, uv * 0.21).g - 0.5) * 0.09 + (1.0 - COLOR.a) * 0.05;
		float off = smoothstep(0.655, 0.663, f);
		vec2 g = uv / vec2(0.30, 0.11);
		g.x += fract(floor(g.y) * 0.5);
		vec2 e = min(fract(g), 1.0 - fract(g)) * vec2(0.30, 0.11);
		float seam = mix(smoothstep(0.004, 0.012, min(e.x, e.y)), 0.86, smoothstep(9.0, 26.0, distance(wpos, CAMERA_POSITION_WORLD)));
		float h = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
		vec3 stone = under.rgb * (0.8 + 0.4 * h) * mix(0.45, 1.0, seam);
		float lip = smoothstep(0.625, 0.655, f) * (1.0 - off);
		col = mix(col * (1.0 + 0.22 * lip), stone * mix(0.62, 1.0, smoothstep(0.66, 0.69, f)), off * flake);
		col *= mix(1.0, 0.82, smoothstep(0.40, 0.37, f)); // damp
	}
	float seam_ = 1.0;
	if (course.x > 0.0) {
		vec2 uv = abs(n.y) > 0.75 ? wpos.xz : (abs(n.x) > abs(n.z) ? wpos.zy : wpos.xy);
		vec2 g = uv / course;
		g.x += fract(floor(g.y) * bond);
		vec2 e = min(fract(g), 1.0 - fract(g)) * course;
		float away = distance(wpos, CAMERA_POSITION_WORLD);
		float soft = max(length(fwidth(uv)), 0.0004);
		float seam = smoothstep(joint * 0.5, joint * 0.5 + max(joint * 0.6, soft * 1.5), min(e.x, e.y));
		float clear = 1.0 - smoothstep(course_far * 0.35, course_far, away);
		float h = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
		float gone = step(1.0 - lost, fract(h * 7.31 + fine * 0.2)) * clear;
		col *= 1.0 + (h - 0.5) * 2.0 * each * mix(0.45, 1.0, clear);
		col *= mix(1.0, 0.55, gone);
		col *= mix(1.0, mix(joint_dark, 1.0, seam), clear);
		seam_ = mix(1.0, seam, clear);
	}
	if (grime > 0.0 && abs(n.y) < 0.6) {
		vec2 uv = abs(n.x) > abs(n.z) ? wpos.zy : wpos.xy;
		float run = texture(brush_tex, uv * vec2(0.23, 0.021) + vec2(0.13, 0.57)).r * 0.6 + texture(brush_tex, uv * vec2(0.71, 0.05)).g * 0.4;
		col *= 1.0 - smoothstep(0.52, 0.60, run + (1.0 - COLOR.a) * 0.10) * grime * 0.34;
	}
	if (damp > 0.0) {
		float w = brush(wpos * 0.085 + vec3(1.7), vec3(0.0, 1.0, 0.0)) + (fine - 0.5) * 0.12 + (0.7 - COLOR.a) * 0.06;
		col *= mix(1.0, 0.70, smoothstep(0.54, 0.575, w) * damp);
	}
	if (two_tone > 0.0) {
		col = mix(col, tone.rgb, smoothstep(0.56, 0.6, b + (fine - 0.5) * 0.25) * two_tone);
	}
	if (grain > 0.0) {
		float s = texture(brush_tex, vec2(dot(wpos, vec3(0.35, 0.2, 0.31)), dot(wpos, vec3(1.7, 2.9, -1.9)))).g;
		col *= 1.0 + (smoothstep(0.52, 0.58, s) * 0.22 - smoothstep(0.42, 0.38, s) * 0.25) * grain;
	}
	col *= 1.0 + smoothstep(0.62, 0.66, b) * patch_amount;
	col *= 1.0 - smoothstep(0.385, 0.365, b) * blot;
	if (edge > 0.0) { // only where the surface turns quickly: the rounded edges
		float turn = length(fwidth(n)) / max(length(fwidth(wpos)), 0.0001);
		col *= 1.0 + smoothstep(4.0, 12.0, turn) * edge * smoothstep(0.25, 0.6, COLOR.a) * (1.0 - smoothstep(14.0, 40.0, distance(wpos, CAMERA_POSITION_WORLD)));
	}
	open = COLOR.a;
	if (growth > 0.0 && n.y > 0.55) {
		float big = brush(wpos * 0.05 + vec3(5.2), vec3(0.0, 1.0, 0.0));
		float tuft = brush(wpos * 0.31 + vec3(3.3), vec3(0.0, 1.0, 0.0));
		float blade = brush(wpos * 1.15 + vec3(7.9), vec3(0.0, 1.0, 0.0));
		float near_wall = smoothstep(0.93, 0.60, open) * smoothstep(0.16, 0.42, open); // it keeps to where nobody walks; under a roof none
		float g = big * 0.46 + fine * 0.18 + tuft * 0.22 + blade * 0.14 + near_wall * 0.085 + (1.0 - seam_) * 0.07;
		float t = 0.600 - 0.055 * growth;
		vec3 green = grown.rgb * (0.62 + 0.40 * tuft + 0.42 * blade) * mix(vec3(1.0), vec3(1.16, 1.02, 0.80), smoothstep(0.50, 0.60, fine));
		col = mix(col, green * 0.62, smoothstep(t - 0.030, t - 0.012, g) * 0.75); // a thin film, then the cushion with its dark rim
		col = mix(col, green, smoothstep(t, t + 0.010, g));
	}
	float ao = smoothstep(0.10, 0.80, open + (fine - 0.5) * 0.16);
	if (moss > 0.0) {
		float big = brush(wpos * 0.045 + vec3(2.3), n);
		float m = smoothstep(0.62, 0.68, big * 0.62 + fine * 0.38 - 0.13 + 0.36 * smoothstep(0.85, 0.5, open) * smoothstep(0.2, 0.45, open)) * moss;
		col = mix(col, moss_col.rgb * (0.85 + fine * 0.4), m * smoothstep(-0.4, 0.4, n.y) * (1.0 - 0.7 * smoothstep(0.6, 0.9, n.y)));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	vec3 dark = mix(vec3(0.16, 0.24, 0.36), vec3(1.0), ao); // corners go to navy, almost black
	vec3 plain = shade.rgb * shade_energy * (0.90 + 0.30 * max(n.y, 0.0) + 0.10 * n.x);
	float sun;
	vec3 round_ = round_light(wpos, CAMERA_POSITION_WORLD, n, 0.5 + (fine - 0.5) * 0.7, plain, sun); // the brush breaks its slow changes up
	sunny = sun;
	EMISSION = col * round_ * mix(0.42, 1.0, ao) * mix(dark, vec3(1.0), 0.5);
	if (glint > 0.0) {
		vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
		float h = dot(n, normalize(v + normalize(vec3(0.35, 1.0, 0.25)))) + (fine - 0.5) * 0.05;
		EMISSION += (col * 0.8 + vec3(0.03, 0.05, 0.05)) * glint * (smoothstep(0.93, 0.945, h) * 0.35 + smoothstep(0.978, 0.985, h) * 0.8) * ao;
	}
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = vec4(f.rgb, f.a * fog_scale);
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + (jit - 0.5) * edge_jitter;
	float lit = smoothstep(0.06, 0.1, ndl) * (0.72 + 0.28 * smoothstep(0.30, 0.36, ndl));
	if (!LIGHT_IS_DIRECTIONAL) { // a lamp's light goes round things, or rooms are all hard black
		lit = 0.18 * smoothstep(-0.75, -0.1, ndl) + 0.82 * lit;
	}
	float att;
	if (LIGHT_IS_DIRECTIONAL) {
		att = min(smoothstep(0.35, 0.65, ATTENUATION), sunny) * mix(0.35, 1.0, smoothstep(0.15, 0.55, open));
		if (att * lit > 0.0) {
			att *= cloud(wpos);
		}
	} else {
		float a = ATTENUATION * (1.0 + (jit - 0.5) * 0.35); // a soft pool with one brushed step in it
		att = pow(clamp(a, 0.0, 1.0), 0.80) * 0.80 + smoothstep(0.20, 0.36, a) * 0.22;
		att *= mix(0.5, 1.0, smoothstep(0.1, 0.5, open));
	}
	vec3 more = lit * att * LIGHT_COLOR / PI;
	if (!LIGHT_IS_DIRECTIONAL) { // pale plaster right behind a lamp keeps its colour
		vec3 there = more * ALBEDO;
		more /= 1.0 + max(max(there.r, max(there.g, there.b)) - 0.22, 0.0) * 1.7;
	}
	DIFFUSE_LIGHT += more;
}
