// The cart's reach, drawn on the ground round it (main/cart_ring.gd): a drum laid through the floor, and each
// pixel under it is found from the depth picture as in mark.gdshader, so the line follows slopes, steps and
// curbs. Only on what faces up and counts by height. It never lands on people (they mark the stencil).
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_not_equal, 1;
#include "ink.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

uniform float radius = 5.0; // metres: the middle of the line
uniform float reach_height = 2.5; // this far over and under the cart's floor
uniform vec4 tint : source_color = vec4(1.0, 0.69, 0.18, 1.0);
uniform vec4 second : source_color = vec4(1.0); // the other crew, while both are at it
uniform float contested = 0.0;
uniform float strength = 0.4;
uniform float yours = 0.0; // you are inside and count

varying flat vec3 centre;
varying flat mat4 world_from_clip;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	world_from_clip = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 w = world_from_clip * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = w.xyz / w.w;
	vec3 nrm = cross(dFdy(at), dFdx(at));
	vec3 d = at - centre;
	float r = length(d.xz);
	float px = clamp(fwidth(r), 0.001, 0.4); // metres of floor under one pixel
	vec3 eye = CAMERA_POSITION_WORLD - at;
	if (dot(nrm, eye) < 0.0) {
		nrm = -nrm;
	}
	// floors and tops only, never a wall or a ceiling; nothing as near as what you hold
	if (r > radius + 0.6 || abs(d.y) > reach_height || nrm.y < 0.5 * length(nrm) || length(eye) < 1.15) {
		discard;
	}
	float half_wide = mix(0.035, 0.07, yours);
	float wide = max(half_wide, px * 0.75); // far off: still a whole line, only paler
	float off = abs(r - radius);
	float thin = mix(1.0, half_wide / wide, 0.55);
	float line = clamp((wide - off) / px + 0.5, 0.0, 1.0) * thin;
	// a hair of shade round the outside, so that it reads on pale stone as well
	float seam = clamp((wide + 0.02 - off) / px + 0.5, 0.0, 1.0) * thin * (1.0 - line) * step(radius, r);
	// and the faintest glow fading inward from it
	float glow = step(r, radius) * pow(clamp(1.0 - (radius - r) / 0.55, 0.0, 1.0), 2.0) * mix(0.12, 0.34, yours);
	float turn = atan(d.z, d.x) / 6.28318 * 14.0 + now * 0.12;
	vec3 col = mix(tint.rgb, second.rgb, contested * step(0.5, fract(turn)));
	float gap = 1.0 - contested * (1.0 - step(0.08, fract(turn * 2.0)));
	float lit = max(line, glow) * strength * gap;
	float dark = seam * strength * 0.55 * gap;
	float alpha = lit + dark * (1.0 - lit);
	if (alpha < 0.008) {
		discard;
	}
	ALBEDO = mix(vec3(0.02, 0.015, 0.03), col, lit / alpha);
	ALPHA = alpha;
	FOG = air(at, CAMERA_POSITION_WORLD);
}
