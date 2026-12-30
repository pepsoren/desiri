// A shaft of light through the dusty air: a sheet along the sun, always turned to the eye, fading at its sides and ends.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "common.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.16;
uniform float streaks = 0.9; // how much brighter its bright streaks are than the rest

varying vec3 wpos;

void vertex() {
	// UV.x across, UV.y from the top down; MODEL's y is the way the light goes, x its width
	vec3 along = normalize((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 mid = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	vec3 side = normalize(cross(along, CAMERA_POSITION_WORLD - mid));
	wpos = mid + side * VERTEX.x * length((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float streak = texture(brush_tex, vec2(UV.x * 0.35 + NODE_POSITION_WORLD.x * 0.13, UV.y * 0.05 + TIME * 0.002)).g;
	float a = pow(1.0 - x * x, 2.0) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.45, UV.y) * (0.9 - 0.5 * streaks + streaks * smoothstep(0.35, 0.65, streak));
	float dist = distance(wpos, CAMERA_POSITION_WORLD);
	a *= smoothstep(1.5, 7.0, dist) * (1.0 - smoothstep(60.0, 95.0, dist));
	ALBEDO = tint.rgb * a * strength;
}
