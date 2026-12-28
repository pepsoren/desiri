// Anka's magnet: a flat field before her, 3.4 by 2.6 m. A hard thin frame with cut corners, and iron filings standing in
// it along the lines that run between the two faces of her hammer. Never a pane: what is behind it stays in sight.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.498, 0.941, 0.769, 1.0);
uniform vec4 crew : source_color = vec4(1.0); // the frame: whose it is
uniform vec2 size = vec2(3.4, 2.6);
uniform vec2 pole = vec2(0.0, 0.0); // where the hammer is in it, metres from its middle
uniform float there = 0.0; // 0 folded in on the hammer .. 1 open
uniform float load = 0.0;
uniform float own = 0.0; // 1: through her own eyes, all of it kept to the sides
uniform vec4 hits[4]; // x, y, when

varying vec3 wpos;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(size.x, -size.y);
	float px = max(length(fwidth(p)) * 0.7, 0.0005);
	float t = drawn(now);
	vec2 q = pole + (p - pole) / max(there, 0.05);
	float v = -1.0;
	vec3 col = tint.rgb;
	float heart = 0.0, body = 1.0;

	// filings: short dashes, one in each cell, along the lines of the field. Coarser from far off
	float cell = own > 0.5 ? 0.10 : px > 0.022 ? 0.34 : px > 0.010 ? 0.21 : 0.13;
	vec2 id = floor(q / cell);
	float r = rnd(id + 3.7), r2 = rnd(id * 1.7 + 11.0);
	vec2 mid = (id + 0.5 + (vec2(r, r2) - 0.5) * 0.30) * cell;
	vec2 a = mid - pole - vec2(-0.42, 0.0), b = mid - pole - vec2(0.42, 0.0);
	vec2 way = a / max(dot(a, a), 0.02) - b / max(dot(b, b), 0.02);
	float near = 0.0;
	for (int i = 0; i < 4; i++) {
		float since = now - hits[i].z;
		near = max(near, step(distance(mid, hits[i].xy), 0.62 - since * 0.9) * step(0.0, since) * step(since, 0.35));
	}
	float shiver = (rnd(id + floor(now * 12.0) * 0.37) - 0.5) * (0.22 + load * 0.9 + near);
	way = normalize(way);
	way = mat2(vec2(cos(shiver), sin(shiver)), vec2(-sin(shiver), cos(shiver))) * way;
	vec2 d = q - mid;
	float long = cell * (0.32 + 0.14 * r2);
	float along = abs(dot(d, way)), across = abs(dot(d, vec2(-way.y, way.x)));
	float wide = max(cell * (own > 0.5 ? 0.045 : 0.062), px * 0.55) * (1.0 - 0.75 * min(along / long, 1.0));
	float keep = step((own > 0.5 ? 0.62 : 0.30) - load * 0.25, r) * step(abs(mid.x), size.x * 0.5 - 0.12) * step(abs(mid.y), size.y * 0.5 - 0.12);
	float f = min(wide - across, long - along) / wide;
	if (keep > 0.5 && f > 0.0) {
		v = f;
		float light = max(near, step(0.80 - load * 0.30, rnd(id + floor(now * 6.0) * 0.61)));
		col = mix(vec3(0.030, 0.038, 0.044), tint.rgb, light);
		heart = near;
		body = light;
	}

	// the frame: the crew's line outside, a restless mint one inside it
	vec2 half_ = size * 0.5 - 0.02;
	vec2 e = abs(q);
	float rim = min(min(half_.x - e.x, half_.y - e.y), (half_.x + half_.y - 0.42 - e.x - e.y) * 0.7071);
	float s = (abs(half_.x - e.x) < abs(half_.y - e.y) ? q.y : q.x) * 1.0;
	float line = max(own > 0.5 ? 0.012 : 0.030, px * 1.3);
	float outer = min(rim, line - rim) / line;
	if (rim > 0.0 && rim < line) {
		v = outer * 2.0;
		col = crew.rgb;
		body = 1.0;
		heart = 0.0;
	}
	float jag = (texture(noise_tex, vec2(s * 0.30 + t * 1.7, t * 0.9)).r - 0.5) * (0.16 + 0.22 * load);
	float thin = max((0.016 + 0.014 * load) * (own > 0.5 ? 0.38 : 1.0), px * 1.1);
	float arc = 1.0 - abs(rim - 0.13 - jag) / thin;
	if (arc > 0.0 && rim > line) {
		v = arc;
		col = tint.rgb;
		body = 1.0;
		heart = step(0.45, arc);
	}
	if (rim < 0.0) {
		v = -1.0;
	}
	if (own > 0.5) { // hers: nothing about the middle of the view, and thinner towards it
		vec2 c = (SCREEN_UV - 0.5) * 2.0;
		float out_ = max(abs(c.x), abs(c.y) * 0.92);
		v -= (1.0 - smoothstep(0.70, 1.0, out_)) * 1.6;
	}
	if (v <= 0.0) {
		discard;
	}
	ALBEDO = body > 0.5 ? tone(col, 1.0, heart) : col;
	ALPHA = cover(v);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.02;
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
