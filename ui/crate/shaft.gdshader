shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Sunlight standing in the dust. It is added to the picture as the eye sees it, not to the
// light: so it warms what is bright and leaves no grey haze on what is dark.
#include "res://ui/crate/noise.gdshaderinc"
uniform sampler2D seen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float much = 0.1;
uniform vec3 colour : source_color = vec3(1.0, 0.851, 0.627);

vec3 to_eye(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

vec3 to_light(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec2 u = vec2(UV.x, 1.0 - UV.y);
	float a = smoothstep(0.0, 0.3, u.x) * smoothstep(1.0, 0.7, u.x) * smoothstep(0.0, 0.3, u.y) * smoothstep(1.0, 0.6, u.y);
	float n = noise2(vec2(u.x * 0.35 + TIME * 0.008, u.y * 0.5 - TIME * 0.02)).r;
	vec3 under = clamp(textureLod(seen, SCREEN_UV, 0.0).rgb, 0.0, 1.0);
	ALBEDO = to_light(min(to_eye(under) + to_eye(colour * a * much * (0.35 + 0.9 * n) * 0.28), 1.0)) - under;
}
