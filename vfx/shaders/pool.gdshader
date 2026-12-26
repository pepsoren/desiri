// The light a lamp throws on the floor. It multiplies what is already there, so the ground gets brighter
// where it is lit and keeps its own colour and strokes: light, not paint.
//   mesh: a fan, local x z in metres, UV.y 0 in the middle .. 1 at the edge
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;
uniform float size = 6.0; // metres to the edge in the open

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float r = length(place.xz);
	float a = atan(place.z, place.x) / 6.28318;
	float fall = 1.0 - clamp(r / size, 0.0, 1.0);
	float cloud = texture(noise_tex, place.xz * 0.13 + vec2(drawn(now) * 0.018, 0.0)).r;
	float bars = texture(noise_tex, vec2(a * 3.0, 0.3 + drawn(now) * 0.01)).r; // the lantern's cage
	// two soft steps, like a wash of paint going over the ground
	float lit = 0.42 + 0.55 * smoothstep(0.34, 0.40, fall + (cloud - 0.5) * 0.30) + 0.95 * smoothstep(0.66, 0.72, fall + (bars - 0.5) * 0.34);
	lit *= smoothstep(0.0, 0.10, fall + 0.02) * power;
	ALBEDO = vec3(1.0) + mix(vec3(1.0), tint.rgb * 1.5, 0.62) * lit;
}
