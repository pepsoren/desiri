// Drawn on the ground: a box laid through the floor. Each pixel under it is found from the depth picture,
// so a circle follows steps and slopes. It never lands on people (they mark the stencil) nor on walls,
// unless the box itself is turned onto one, see mark_on() in kit.gd.
//   form 0 an area you should read: a hard rim, hatching, filling up as `fill` goes 0..1
//        1 cracks spreading from the middle     2 a torn burst (scorch, wet)     3 a ring of sound
//        4 a place that does you good: rim and slow petals     5 a pit
//        6 a star of blades that point in from the edge and close as `fill` goes 0..1: where a spear comes down
//        7 the floor split by one: narrow cracks out to the edge, lit along it as far out as `fill`
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_not_equal, 1;
#include "ink.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

instance uniform vec4 tint : source_color = vec4(1.0); // the hero's
instance uniform vec4 crew : source_color = vec4(1.0); // the rim: whose it is
instance uniform float form = 0.0;
instance uniform float radius = 1.0; // metres
instance uniform float fill = 0.0;
instance uniform float age = 0.0; // 0 whole .. 1 gone
instance uniform float seed = 0.0;
instance uniform float slope = 0.0; // metres up or down for each metre out that still count as the same floor
instance uniform float inner = 0.0; // metres left empty in the middle (your own feet)

varying flat vec3 centre;
varying flat mat3 upright; // from the world to the axes of the box: turned, it lies on a wall
varying flat mat4 world_from_clip;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	upright = transpose(mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz)));
	world_from_clip = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 w = world_from_clip * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = w.xyz / w.w;
	vec3 nrm = upright * normalize(cross(dFdy(at), dFdx(at)));
	vec3 d = upright * (at - centre);
	float r = length(d.xz);
	float px = max(fwidth(r), 0.0005);
	if (r > radius || abs(d.y) > 0.75 + r * slope || abs(nrm.y) < 0.45) {
		discard;
	}
	float q = r / radius;
	float a = atan(d.z, d.x);
	vec2 turnuv = vec2(a / 6.28318, 0.0);
	float n = textureLod(noise_tex, d.xz * 0.23 + seed * 3.1, 0.0).r;
	float ragged = (n - 0.5) * 0.16;
	vec3 col = tint.rgb;
	float alpha = 0.0;
	float gone = smoothstep(0.0, 1.0, age);
	if (form < 0.5 || form > 3.5 && form < 4.5) {
		float edge = clamp(0.055 * sqrt(radius), 0.05, 0.16);
		float rim = 1.0 - smoothstep(edge - px, edge + px, radius - r);
		// a second thin line inside, broken into strokes that drift round
		float t = drawn(now) * 0.35;
		float strokes = step(0.38, fract(a / 6.28318 * floor(radius * 3.0 + 4.0) + t));
		float second = strokes * (1.0 - smoothstep(edge * 0.35, edge * 0.35 + px, abs(radius - r - edge * 2.6)));
		col = mix(tint.rgb, crew.rgb, max(rim, 0.0));
		if (form < 0.5) {
			float hatch = step(0.80, fract((d.x + d.z) * 1.15 + ragged));
			float filled = step(q + ragged * 0.6, fill);
			float front = filled * step(fill - 0.05, q + ragged * 0.6) * step(fill, 0.99);
			float big = clamp(3.5 / radius, 0.35, 1.0); // the wider it is, the less of the floor it takes
			alpha = max(max(rim, second * 0.8), max(hatch * 0.30 * big * step(0.0, fill), filled * 0.26 * big + front * 0.6 * mix(big, 1.0, 0.4)));
			alpha = max(alpha, fill < 0.0 ? 0.02 : 0.07 * big);
			col = mix(col, mix(crew.rgb, tint.rgb, 0.45), (1.0 - rim) * (1.0 - front));
			col = mix(col, tone(tint.rgb, 1.0, 1.0), front * (1.0 - rim));
		} else {
			float wave = fract(q * 1.6 - now * 0.35 + ragged * 0.5);
			float petal = step(0.90, wave) * step(0.35, textureLod(noise_tex, d.xz * 0.11 + vec2(drawn(now) * 0.02), 0.0).r) * step(q, 0.93);
			alpha = max(max(rim, second * 0.7), max(petal * 0.45, 0.055));
		}
	} else if (form < 1.5) {
		float c = textureLod(noise_tex, d.xz * 0.115 + seed, 0.0).b;
		float spokes = abs(fract(a / 6.28318 * 9.0 + (textureLod(noise_tex, vec2(q * 0.4, seed), 0.0).r - 0.5) * 0.9 + floor(q * 2.4) * 0.37) - 0.5) * r;
		float width = mix(0.05, 0.22, 1.0 - q);
		float reach = fill + ragged * 1.4;
		float crack = max(1.0 - smoothstep(0.10 * (1.15 - q), 0.10 * (1.15 - q) + 0.05, c), 1.0 - smoothstep(width * 0.6, width * 0.6 + px * 1.5, spokes));
		crack *= step(q, reach);
		float glow = crack * step(c, 0.055 * (1.2 - q)) * step(q, reach * 0.94);
		glow *= step(0.01, crew.r + crew.a); // crew set to clear black: dead stone, nothing burns down there
		col = mix(vec3(0.018, 0.012, 0.03), tone(tint.rgb, 1.0, step(q, fill * 0.45)), glow * (1.0 - gone));
		alpha = crack * step(gone * 1.1, n + 0.05);
	} else if (form < 2.5) {
		float s = textureLod(noise_tex, vec2(a / 6.28318 * 2.0 + seed, q * 0.10), 0.0).r;
		float v = 1.0 - q - s * 0.62 - gone * (0.3 + n * 0.6);
		alpha = smoothstep(0.0, px / radius * 2.0, v) * 0.82;
		col = tone(tint.rgb, step(v, 0.10) * (1.0 - gone), 0.0) * 0.55;
	} else if (form < 3.5) {
		float where_ = fill * radius;
		float wide = clamp(radius * 0.05, 0.10, 0.28) * (1.0 - gone * 0.8);
		float back = where_ - r;
		float s = textureLod(noise_tex, vec2(a / 6.28318 * 3.0 + seed, 0.2), 0.0).r;
		float hard = step(0.0, back) * step(back, wide);
		float torn = step(0.0, back) * step(back, wide * (1.0 + s * 5.0)) * step(gone, s + 0.1);
		col = mix(tint.rgb, crew.rgb, hard * crew.a);
		col = tone(col, 1.0, step(back, wide * 0.3) * 0.7 * step(0.0, back));
		alpha = max(hard, torn * 0.55) * (1.0 - gone * gone);
	} else if (form > 5.5) {
		float many = form > 6.5 ? 10.0 : clamp(floor(radius * 2.0 + 4.0), 6.0, 9.0);
		float turn_ = a / 6.28318 * many;
		float id = mod(floor(turn_), many);
		float h = fract(sin(id * 12.99 + floor(seed * 40.0)) * 437.58);
		float off = (fract(turn_) - 0.5 - (h - 0.5) * 0.45) * 6.28318 / many * r; // metres beside the middle of this one
		if (form > 6.5) { // stone breaks in straight pieces
			off += (abs(fract(r * (0.75 + h) / sqrt(radius / 2.4) + h * 7.0) - 0.5) - 0.25) * 0.24 * min(1.0, radius / 2.4) * min(q * 2.5, 1.0) + (abs(fract(r * 3.1 + h * 3.0) - 0.5) - 0.25) * 0.05 * min(1.0, radius / 1.2);
		}
		float share = sqrt(radius / 2.4);
		if (form < 6.5) {
			float from = 1.0 - mix(mix(0.20, 0.34, h), 1.0, fill);
			float s = (q - from) / max(1.0 - from, 0.001);
			float w = 0.135 * share * pow(clamp(s, 0.0, 1.0), 0.7) * min(1.0, (1.0 - q) * radius / (0.16 * share)) * step(0.0, s);
			w = max(w, px * 0.8 * step(0.0, s));
			float in_ = 1.0 - smoothstep(w - px, w + px * 0.5, abs(off));
			float dark = 1.0 - smoothstep(w + 0.045 * share - px, w + 0.045 * share + px, abs(off));
			col = mix(tint.rgb * tint.rgb * 0.22, mix(tint.rgb, crew.rgb, step(0.62, s) * crew.a), in_);
			alpha = max(in_, dark * step(0.0, s) * 0.75);
			float slit = max(1.0 - smoothstep(0.035 * share, 0.035 * share + px, abs(d.x) + max(0.0, abs(d.z) - 0.22 * share)), 1.0 - smoothstep(0.035 * share, 0.035 * share + px, abs(d.z) + max(0.0, abs(d.x) - 0.22 * share)));
			col = mix(col, tint.rgb, slit);
			alpha = max(max(alpha, slit), 0.10 + 0.14 * fill); // and the floor between them a shade darker: all of it is meant
			col = alpha < 0.3 ? crew.rgb * 0.35 : col;
		} else {
			float reach = h > 0.45 ? 1.0 : 0.55 + h * 0.6;
			float w = min(0.050 * share, r * 0.10) * pow(clamp(1.0 - q / reach, 0.0, 1.0), 0.7);
			w = max(w, px * 0.6) * step(q, reach);
			float in_ = 1.0 - smoothstep(w - px * 0.5, w + px * 0.5, abs(off));
			float lit = (1.0 - smoothstep(w + 0.022 * share, w + 0.022 * share + px, abs(off))) * step(q, min(reach, fill + (n - 0.5) * 0.12));
			col = mix(tint.rgb, vec3(0.022, 0.018, 0.020), in_);
			alpha = max(in_ * step(gone * 1.1, n + 0.05), lit);
		}
	} else {
		float edge = 1.0 - q - n * 0.10;
		alpha = smoothstep(0.0, 0.01 + px / radius, edge) * step(gone, n + 0.02);
		float ledge = step(edge, 0.05);
		float glow = step(0.05, edge) * step(edge, 0.085);
		vec3 dark = mix(vec3(0.010, 0.007, 0.018), tint.rgb * 0.10, step(edge, 0.24));
		col = mix(mix(dark, tint.rgb, glow), vec3(0.23, 0.21, 0.22), ledge);
	}
	alpha *= step(inner, r);
	if (form < 0.5 || form > 2.5 && form < 5.5) {
		alpha *= step(gone, 0.98) * (form > 4.5 ? 1.0 : 1.0 - gone);
	}
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha * tint.a;
	FOG = air(at, CAMERA_POSITION_WORLD);
}
