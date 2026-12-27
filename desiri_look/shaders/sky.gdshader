// Heavy cloud with one break in it, where the low sun comes through.
shader_type sky;
#include "common.gdshaderinc"

uniform vec3 sun_dir = vec3(-0.3, 0.5, -0.8);
// The brush goes round the horizon a whole number of times, so the picture's two ends meet without a line.
const float TURN = 0.31830989; // 1 / PI: once round is 2

uniform vec4 gap : source_color = vec4(0.98, 0.86, 0.62, 1.0);

vec2 round_brush(vec2 uv, vec2 many, vec2 off) {
	vec2 at = uv * many + off;
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	dx.x -= round(dx.x); // where the turn ends the numbers jump by whole pictures, the picture does not
	dy.x -= round(dy.x);
	return textureGrad(brush_tex, at, dx, dy).rg;
}

void sky() {
	vec3 col = air_colour(EYEDIR);
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) * TURN, EYEDIR.y * 0.9);
	float b = round_brush(uv, vec2(0.5, 1.1), vec2(0.0)).r + (round_brush(uv, vec2(2.5, 2.3), vec2(0.0)).g - 0.5) * 0.3;
	float c = round_brush(uv, vec2(1.5, 3.1), vec2(0.3, TIME * 0.0006)).r + (round_brush(uv, vec2(5.0, 5.0), vec2(0.0)).g - 0.5) * 0.25;
	col *= 1.0 + smoothstep(0.52, 0.66, b) * 0.35 * smoothstep(0.0, 0.12, EYEDIR.y);
	col *= 1.0 - smoothstep(0.50, 0.30, b) * 0.12;
	float d = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	float body = smoothstep(0.40, 0.66, c); // the thick of the cloud, soft at its edges
	col *= 1.0 - 0.16 * body * smoothstep(0.0, 0.2, EYEDIR.y);
	// the cloud on the sun's side is lit through, most where it is thin
	float wide = pow(d, 5.0);
	float close = pow(d, 28.0);
	col += (fog_far_col.rgb * 0.9 + gap.rgb * 0.22) * wide * mix(1.0, 0.45, body);
	col = mix(col, gap.rgb, clamp(close * mix(1.15, 0.30, body), 0.0, 0.92));
	col += gap.rgb * smoothstep(0.11, 0.0, abs(c - 0.44)) * pow(d, 9.0) * 0.16; // thin edges catch it
	COLOR = col;
}
