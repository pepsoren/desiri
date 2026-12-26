// Thin, slightly jagged bright rim, drawn as next_pass of surface_other. Never used on the
// player's own hands and gun. Needs smooth normals: a hard edge splits the rim open.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
stencil_mode read, compare_not_equal, 1;
#include "common.gdshaderinc"

uniform vec4 rim : source_color = vec4(0.45, 0.8, 1.0, 1.0);
instance uniform float figure = 0.0;
uniform float width_px = 1.7; // at 1080p
uniform float energy = 1.15;
uniform float far_width = 0.6; // share of width_px left at far_distance, so thin limbs stay themselves
uniform float near_distance = 8.0;
uniform float far_distance = 30.0;
uniform float fog_scale = 0.3;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 vn = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy * VIEWPORT_SIZE;
	d = length(d) > 0.0001 ? normalize(d) : vec2(0.0);
	float j = textureLod(brush_tex, wpos.xy * 0.9 + wpos.z * 0.37, 0.0).g;
	// thicker on the side the sky is on, thinner underneath, ragged along the way
	float side = mix(0.45, 1.25, clamp(dot(d, normalize(vec2(0.5, 0.85))) * 0.6 + 0.5, 0.0, 1.0));
	float w = width_px * side * (0.3 + 1.6 * clamp((j - 0.3) * 2.0, 0.0, 1.0)) * VIEWPORT_SIZE.y / 1080.0;
	// thinner far away, so thin limbs are not swallowed by their own rim
	w *= mix(1.0, far_width, smoothstep(near_distance, far_distance, length(wpos - CAMERA_POSITION_WORLD)));
	clip.xy += d * w / VIEWPORT_SIZE * 2.0 * clip.w;
	POSITION = clip;
}

void fragment() {
	if (figure > 0.0 && too_near(FRAGCOORD.xy, MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD, 0.95, 1.3)) {
		discard;
	}
	ALBEDO = rim.rgb * energy;
	ALPHA = 1.0;
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = vec4(f.rgb, f.a * fog_scale); // the rim cuts through the fog
}
