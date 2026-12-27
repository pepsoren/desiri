// Smooth flat colour, hard drop into dark tinted shadow, big rough-edged patches of light.
#include "common.gdshaderinc"

uniform vec4 base : source_color = vec4(0.4, 0.45, 0.45, 1.0);
uniform vec4 shade : source_color = vec4(0.3, 0.38, 0.5, 1.0); // shadow = base * shade
uniform float shade_energy = 0.55;
uniform float own_shade = 0.35; // how much of it stays where the map knows its own light
uniform float patch_amount = 0.35; // lighter brushed patches
uniform float patch_scale = 0.11;
uniform float blot = 0.22; // darker brushed patches
uniform float joints = 0.0; // stone courses: strength of the dark seams
uniform vec2 joint_size = vec2(1.3, 0.55);
uniform float moss = 0.0;
uniform vec4 moss_col : source_color = vec4(0.14, 0.22, 0.13, 1.0);
uniform float wet = 0.0; // darken just above the water
uniform float paint = 1.0; // vertex colours are stored divided by this
uniform float glint = 0.0; // polished metal: hard painted highlights
uniform float fog_fixed = 0.0; // far ruins: this much air in front of them wherever you stand
uniform float fog_scale = 1.0;
uniform float edge_jitter = 0.22; // how ragged the light/shadow line is
uniform float lamp_most = 1.0; // of a lamp right beside it: skin must not burn out next to the cart
#ifdef HEATS
// Iron that gets red-hot (Moda's barrels). UV2.x: how much of this point is that iron,
// UV2.y: how far along it, 0 at the motor end, 1 at the muzzles, which get hottest.
instance uniform float heat = 0.0;
uniform vec4 heat_dull : source_color = vec4(0.36, 0.045, 0.05, 1.0);
uniform vec4 heat_hot : source_color = vec4(0.74, 0.055, 0.035, 1.0); // red: amber is the cart's
uniform vec4 heat_white : source_color = vec4(1.0, 0.36, 0.30, 1.0); // the very muzzles
#endif

varying vec3 wpos;
varying vec3 wnrm;
varying float jit;
varying float sunny;

void vertex() {
#ifdef TOWED
	VERTEX = towed(VERTEX);
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#ifdef CAST_PUSH
	// People throw their shadow from a little behind themselves: noses and folds then stop
	// smearing ragged shade over the face, while an arm or a chin still shades what is below it.
	if (IN_SHADOW_PASS) {
		vec3 away = -normalize(INV_VIEW_MATRIX[2].xyz);
		VERTEX += (inverse(MODEL_MATRIX) * vec4(away * CAST_PUSH, 0.0)).xyz;
	}
#endif
}

float seam(vec2 uv) {
	vec2 g = uv / joint_size;
	float row = floor(g.y);
	g.x += fract(row * 0.618) ;
	vec2 cell = fract(g) * joint_size;
	vec2 d = min(cell, joint_size - cell);
	float wob = (texture(brush_tex, uv * 0.23).g - 0.5) * 0.05;
	return 1.0 - smoothstep(0.012, 0.028, min(d.x, d.y) + wob);
}

void fragment() {
#ifdef FADES_NEAR
	if (!IN_SHADOW_PASS && figure > 0.0 && too_near(FRAGCOORD.xy, MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD, 0.5, 0.95)) {
		discard;
	}
#endif
	vec3 n = normalize(wnrm);
	float b = brush(wpos * patch_scale, n);
	float fine = brush(wpos * patch_scale * 1.7 + vec3(4.1), n);
	jit = fine;
	vec3 col = base.rgb * COLOR.rgb * paint;
	col *= 1.0 + smoothstep(0.62, 0.66, b) * patch_amount;
	col *= 1.0 - smoothstep(0.385, 0.365, b) * blot;
	if (joints > 0.0) {
		vec3 an = abs(n);
		vec2 uv = an.y > 0.7 ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
		col *= 1.0 - seam(uv) * joints * step(an.y, 0.97);
		if (an.y > 0.97) {
			col *= 1.0 - seam(uv.xy) * joints * 0.8;
		}
		// whole stones a shade lighter or darker
		vec2 g = uv / joint_size;
		g.x += fract(floor(g.y) * 0.618);
		float h = fract(sin(dot(floor(g), vec2(12.99, 78.23))) * 43758.5);
		col *= 0.9 + 0.2 * h;
	}
	if (moss > 0.0) {
		float m = smoothstep(0.55, 0.57, fine + max(n.y, 0.0) * 0.14 - 0.05) * moss;
		col = mix(col, moss_col.rgb, m * smoothstep(-0.2, 0.6, n.y));
	}
	if (wet > 0.0) {
		col *= 1.0 - wet * (1.0 - smoothstep(0.08, 0.4, wpos.y + (fine - 0.5) * 0.5));
	}
#ifdef HEATS
	float hot = UV2.x * clamp(heat * (0.60 + 0.45 * UV2.y), 0.0, 1.0);
	col = mix(col, heat_dull.rgb, smoothstep(0.18, 0.55, hot));
	col = mix(col, heat_hot.rgb, smoothstep(0.55, 0.96, hot));
	float tips = smoothstep(0.90, 1.0, hot) * smoothstep(0.82, 0.95, UV2.y);
	col = mix(col, heat_white.rgb, tips);
#endif
	ALBEDO = col;
	ROUGHNESS = 1.0;
	// the "shadow" colour is always there; lights only add the lit patch on top
	vec3 plain = shade.rgb * shade_energy * (1.0 + 0.25 * max(n.y, 0.0));
	float sun;
	vec3 round_ = round_light(wpos, CAMERA_POSITION_WORLD, n, 0.3, plain, sun);
	sunny = sun;
	// people and things keep some of their own shade: a colour one knows them by must not drown
	EMISSION = col * mix(round_ * (0.6 + shade.rgb), plain, light_from.w < 0.5 ? 1.0 : own_shade);
#ifdef HEATS
	// its own light, so it reads in shade: in two bands, the side you look straight at the brighter
	float facing = step(0.55 + (fine - 0.5) * 0.3, dot(n, normalize(CAMERA_POSITION_WORLD - wpos)));
	EMISSION += mix(heat_hot.rgb, heat_white.rgb, tips) * smoothstep(0.55, 1.0, hot) * (0.18 + 0.60 * facing);
#endif
	if (glint > 0.0) {
		vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
		float h = dot(n, normalize(v + normalize(vec3(0.35, 1.0, 0.25)))) + (fine - 0.5) * 0.04;
		float low = dot(n, normalize(v + normalize(vec3(-0.6, 0.25, -0.5)))) + (fine - 0.5) * 0.04;
		EMISSION += (col * 0.9 + vec3(0.10, 0.075, 0.035)) * glint * (smoothstep(0.930, 0.940, h) * 0.8 + smoothstep(0.978, 0.984, h) * 2.2 + smoothstep(0.955, 0.965, low) * 0.7);
	}
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	if (fog_fixed > 0.0) {
		f.rgb = air_colour(vec3(0.0, 0.12, 1.0)) * 0.74; // a shade under the sky, so they stand against it
		f.a = clamp(fog_fixed + (1.0 - smoothstep(4.0, 26.0, wpos.y)) * 0.22, 0.0, 0.96);
	}
	FOG = vec4(f.rgb, f.a * fog_scale);
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + (jit - 0.5) * edge_jitter;
	float lit = smoothstep(0.06, 0.1, ndl) * (0.72 + 0.28 * smoothstep(0.58, 0.62, ndl));
	float att;
	if (LIGHT_IS_DIRECTIONAL) {
		att = min(smoothstep(0.35, 0.65, ATTENUATION), sunny) * cloud(wpos);
	} else {
		float a = ATTENUATION + (jit - 0.5) * 0.03 * step(0.1, edge_jitter);
		att = smoothstep(0.012, 0.035, a) * 0.16 + smoothstep(0.08, 0.11, a) * 0.22
			+ smoothstep(0.22, 0.26, a) * 0.27 + smoothstep(0.46, 0.52, a) * 0.35;
		att = min(att, lamp_most) * (SPECULAR_AMOUNT < 0.1 ? 0.5 : 1.0); // the maps' lamps are bright for the walls' sake
	}
	vec3 colour = LIGHT_COLOR;
	if (lamp_most < 1.0 && !LIGHT_IS_DIRECTIONAL) { // warm on people, not orange
		colour = mix(colour, vec3(dot(colour, vec3(0.3, 0.6, 0.1))), 0.55);
	}
	if (LIGHT_IS_DIRECTIONAL) { // pale skin and white cloth keep their folds in full sun
		vec3 there = ALBEDO * colour / PI;
		float most = max(there.r, max(there.g, there.b));
		if (most > 0.45) {
			colour *= (0.45 + 0.24 * (1.0 - exp((0.45 - most) / 0.24))) / most;
		}
	}
	vec3 more = lit * att * colour / PI;
	if (lamp_most < 1.0) { // however many lights there are, a pale arm never goes white
		vec3 there = DIFFUSE_LIGHT * ALBEDO;
		more *= clamp(1.0 - max(there.r, max(there.g, there.b)) / 0.70, 0.0, 1.0);
		vec3 then = more * ALBEDO;
		more /= 1.0 + max(max(then.r, max(then.g, then.b)) - 0.45, 0.0) * 1.2;
	}
	DIFFUSE_LIGHT += more;
}
