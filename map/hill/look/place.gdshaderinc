// The hill: the game's flat painted light, plus shadow gathered in corners (vertex alpha), flaking plaster, moss, worn edges.
#include "res://desiri_look/shaders/common.gdshaderinc"

uniform vec4 shade : source_color = vec4(0.40, 0.48, 0.58, 1.0);
uniform float shade_energy = 1.22;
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
uniform float two_tone = 0.0; // grass and earth in big soft patches
uniform vec4 tone : source_color = vec4(0.3, 0.27, 0.2, 1.0);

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
	vec3 col = COLOR.rgb * 1.6 * dye.rgb;
	if (flake > 0.0) {
		vec2 uv = abs(n.x) > abs(n.z) ? wpos.zy : wpos.xy;
		float f = texture(brush_tex, uv * vec2(0.034, 0.042) + vec2(0.37, 0.11)).r + (texture(brush_tex, uv * 0.21).g - 0.5) * 0.09 + (1.0 - COLOR.a) * 0.05;
		float off = smoothstep(0.655, 0.663, f);
		vec2 g = uv / vec2(0.62, 0.3);
		g.x += fract(floor(g.y) * 0.5);
		vec2 e = min(fract(g), 1.0 - fract(g)) * vec2(0.62, 0.3);
		float seam = smoothstep(0.012, 0.03, min(e.x, e.y));
		float h = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
		vec3 stone = under.rgb * (0.8 + 0.4 * h) * mix(0.45, 1.0, seam);
		float lip = smoothstep(0.625, 0.655, f) * (1.0 - off);
		col = mix(col * (1.0 + 0.22 * lip), stone * mix(0.62, 1.0, smoothstep(0.66, 0.69, f)), off * flake);
		col *= mix(1.0, 0.82, smoothstep(0.40, 0.37, f)); // damp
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
