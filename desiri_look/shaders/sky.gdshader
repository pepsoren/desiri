// Heavy cloud with one break in it, where the low sun comes through.
shader_type sky;
#include "common.gdshaderinc"

uniform vec3 sun_dir = vec3(-0.3, 0.5, -0.8);
uniform vec4 gap : source_color = vec4(0.98, 0.86, 0.62, 1.0);

void sky() {
	vec3 col = air_colour(EYEDIR);
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) * 0.32, EYEDIR.y * 0.9);
	float b = texture(brush_tex, uv * vec2(0.55, 1.1)).r + (texture(brush_tex, uv * 2.3).g - 0.5) * 0.3;
	float c = texture(brush_tex, uv * vec2(1.3, 3.1) + vec2(0.3, TIME * 0.0006)).r + (texture(brush_tex, uv * 5.0).g - 0.5) * 0.25;
	col *= 1.0 + smoothstep(0.52, 0.66, b) * 0.35 * smoothstep(0.0, 0.12, EYEDIR.y);
	col *= 1.0 - smoothstep(0.50, 0.30, b) * 0.12;
	float d = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	float near = pow(d, 7.0);
	col += fog_far_col.rgb * near * 0.75; // the cloud round it is lit through
	float open = pow(d, 26.0) * (0.55 + 0.9 * smoothstep(0.4, 0.62, c));
	col = mix(col, gap.rgb, clamp(open, 0.0, 1.0) * 0.8);
	// bright rims on the clouds near it
	col += gap.rgb * smoothstep(0.05, 0.0, abs(c - 0.52)) * pow(d, 10.0) * 0.30;
	COLOR = col;
}
