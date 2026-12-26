// Ground that is about to burn: hatched, and filling from the middle outward as the time runs out.
//   mesh as for pool.gdshader
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0); // whose it is
uniform vec4 fire : source_color = vec4(1.0); // what it is
uniform float fill = 0.0;

varying vec3 place;
varying vec3 wpos;

void vertex() {
	place = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, place.xz * 0.21 + drawn(now) * 0.03).r;
	float q = UV.y + (n - 0.5) * 0.12;
	float hatch = step(0.78, fract((place.x + place.z) * 1.15 + n * 0.15));
	float inside = step(q, fill);
	float front = inside * step(fill - 0.07, q);
	ALBEDO = mix(mix(tint.rgb, fire.rgb, 0.25 * inside), tone(fire.rgb, 1.0, 1.0), front);
	ALPHA = max(max(0.08, hatch * 0.34), inside * 0.30 + front * 0.6);
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
