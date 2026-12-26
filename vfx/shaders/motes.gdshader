// The air is never still: dust and ash drifting round the eye. One draw; each speck finds its own way from the
// time, in a box that goes along with the eye. Those near the cart catch its light.
//   custom: where in the box (0..1), size (0..1); colour alpha: kind (0 dust, 1 a flake of ash)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
#include "ink.gdshaderinc"

const vec3 BOX = vec3(30.0, 11.0, 30.0);
uniform vec3 wind = vec3(0.55, -0.10, 0.22);
uniform vec3 warm_at = vec3(0.0, -999.0, 0.0); // the cart
uniform vec4 warm : source_color = vec4(1.0, 0.69, 0.18, 1.0);

varying flat vec4 col;
varying vec2 at_;

void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	float flake = COLOR.a;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = r * BOX + wind * now * mix(0.7, 1.5, r.y) * mix(1.0, 1.4, flake) - vec3(0.0, now * 0.28 * flake, 0.0);
	p += vec3(sin(now * 0.7 + r.z * 40.0), sin(now * 0.5 + r.x * 50.0) * 0.6, cos(now * 0.6 + r.y * 45.0)) * mix(0.35, 0.7, flake);
	p = mod(p - cam, BOX) - BOX * 0.5;
	vec3 at = cam + p;
	float dist = length(p);
	float size = mix(0.009, 0.022, INSTANCE_CUSTOM.w) * mix(1.0, 1.7, flake);
	size = max(size, dist * 0.0011);
	size *= smoothstep(1.2, 2.6, dist); // never in one's face
	float a = now * mix(0.3, 2.2, flake) + r.x * 6.28;
	vec2 c = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (VERTEX.xy * vec2(1.0, mix(1.0, 0.35 + 0.65 * abs(sin(now * 1.7 + r.z * 20.0)), flake)));
	at += (INV_VIEW_MATRIX[0].xyz * c.x + INV_VIEW_MATRIX[1].xyz * c.y) * size;
	float lit = 1.0 - smoothstep(1.5, 6.5, distance(at, warm_at));
	vec3 base = mix(fog_far_col.rgb * 2.1, fog_far_col.rgb * 1.2 + 0.05, flake);
	col = vec4(mix(base, warm.rgb * 1.2, lit * 0.85), (1.0 - smoothstep(9.0, 15.0, dist)) * mix(0.55, 0.8, max(lit, flake * 0.5)));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	at_ = VERTEX.xy * 0.0 + UV * 2.0 - 1.0;
}

void fragment() {
	float d = abs(at_.x) + abs(at_.y) * 0.8;
	ALBEDO = col.rgb;
	ALPHA = col.a * step(d, 0.95);
}
