// The cel paint of the crate's stage: the game's own look (surface_body.gdshaderinc) under a light of its own, so it is
// the same whatever map is up. Sun with hard edges, cool shade, brushed patches, wood grain, rust, worn edges.
#include "res://ui/crate/noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 shade = vec3(0.1); // linear
uniform float shade_much = 1.0;
uniform vec3 rim : source_color = vec3(0.0);
uniform vec3 rust_col : source_color = vec3(0.42, 0.2, 0.09);
uniform float srgb = 1.0; // colours of its own shapes are as picked, those of the game's models are linear
uniform float grain = 0.0;
uniform float rust = 0.0;
uniform float wear = 0.0;
uniform float patches = 0.16;
uniform float size = 0.35;
uniform float seed = 0.0;
uniform float dirt = 0.0;
uniform float dirt_top = 1.0;
uniform float glint = 0.0;
uniform vec4 lamp_at = vec4(0.0, 0.0, 0.0, 1.0); // w: how far it reaches
uniform vec3 lamp_col = vec3(0.0);
#ifdef FLOOR
uniform float fade = 7.4;
#endif

varying vec4 face;
varying vec3 own_at;
varying vec3 own_n;
varying vec3 world;
varying float fine;

float steps(float a) {
	return smoothstep(0.012, 0.035, a) * 0.16 + smoothstep(0.08, 0.11, a) * 0.22 + smoothstep(0.22, 0.26, a) * 0.27
			+ smoothstep(0.46, 0.52, a) * 0.35;
}

#ifndef OWN_VERTEX
void vertex() {
	face = CUSTOM1;
	own_at = VERTEX;
	own_n = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
#endif

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 on = normalize(own_n);
	vec3 q = own_at * size + seed;
	float b = brushed(q, on);
	fine = brushed(q * 1.7 + 4.1, on);
	vec3 col = COLOR.rgb;
	if (srgb > 0.5) {
		col = mix(pow((col + 0.055) / 1.055, vec3(2.4)), col / 12.92, lessThan(col, vec3(0.04045)));
	}
	col *= tint;
	col *= 1.0 + smoothstep(0.60, 0.64, b) * patches;
	col *= 1.0 - smoothstep(0.40, 0.37, b) * patches * 0.75;
	if (grain > 0.0) {
		float l = noise2(vec2(face.x * 1.9 + seed, face.y * 0.11)).g;
		float l2 = noise2(vec2(face.x * 4.3, face.y * 0.16 + seed)).r;
		col *= 1.0 - smoothstep(0.56, 0.60, l) * 0.30 * grain;
		col *= 1.0 - smoothstep(0.62, 0.66, l2) * 0.22 * grain;
		col *= 1.0 + smoothstep(0.36, 0.32, l) * 0.20 * grain;
	}
	if (rust > 0.0) {
		float r = brushed(own_at * 1.35 + seed + 9.0, on);
		col = mix(col, rust_col * (0.75 + 0.5 * fine), smoothstep(0.70 - rust * 0.3, 0.73 - rust * 0.3, r));
	}
	if (wear > 0.0 && face.z > 0.0) {
		vec2 d = min(face.xy, face.zw - face.xy);
		float e = min(d.x, d.y) + (fine - 0.5) * 0.028;
		col = mix(col, col * 1.55 + 0.018, (1.0 - smoothstep(0.006, 0.011, e)) * wear);
	}
	if (dirt > 0.0) {
		col = mix(col, vec3(0.055, 0.045, 0.034), dirt * (1.0 - smoothstep(0.0, 0.05, world.y / dirt_top - 0.35 - (b - 0.5) * 1.5)));
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 glow = col * shade * shade_much * (1.0 + 0.35 * wn.y);
	if (lamp_col.g > 0.0) {
		vec3 to = lamp_at.xyz - world;
		float d = length(to);
		float a = pow(clamp(1.0 - d / lamp_at.w, 0.0, 1.0), 1.6);
		float k = dot(wn, to / d) + (fine - 0.5) * 0.2;
		glow += col * lamp_col * smoothstep(0.02, 0.07, k) * (0.6 + 0.4 * smoothstep(0.5, 0.54, k)) * steps(a + (fine - 0.5) * 0.03);
	}
	float edge = 1.0 - max(dot(n, VIEW), 0.0);
	glow += rim * smoothstep(0.66, 0.70, edge + (fine - 0.5) * 0.08) * smoothstep(-0.35, 0.25, wn.y * 0.5 - wn.z * 0.6 + abs(wn.x) * 0.4);
	if (glint > 0.0) {
		vec3 from = normalize((VIEW_MATRIX * vec4(0.35, 1.0, 0.35, 0.0)).xyz);
		float h = dot(n, normalize(VIEW + from)) + (fine - 0.5) * 0.04;
		glow += (col * 0.9 + 0.05) * glint * (smoothstep(0.93, 0.94, h) * 0.5 + smoothstep(0.978, 0.984, h) * 1.2);
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
#ifdef FLOOR
	ALPHA = 1.0 - smoothstep(fade * 0.42, fade, length(world.xz * vec2(0.62, 1.0)) + (b - 0.5) * 1.4);
#endif
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + (fine - 0.5) * 0.2;
	float lit = smoothstep(0.05, 0.09, ndl) * (0.70 + 0.30 * smoothstep(0.55, 0.59, ndl));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit * smoothstep(0.35, 0.65, ATTENUATION);
}
