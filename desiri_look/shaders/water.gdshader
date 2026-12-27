// Dark teal water, flat foam shapes along the edges, warm broken reflection of the cart.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"

uniform vec4 deep : source_color = vec4(0.028, 0.088, 0.1, 1.0);
uniform vec4 sheen : source_color = vec4(0.11, 0.25, 0.25, 1.0);
uniform vec4 foam : source_color = vec4(0.17, 0.35, 0.36, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.62, 0.2, 1.0);
uniform vec3 cart_pos = vec3(0.0, 2.0, -11.0);
uniform float cart_on = 1.0;
uniform float streaks = 1.0; // strength of the painted light and dark strokes
// distance (m, 0..4) from the nearest solid, baked from the map by Look.foam_map()
uniform sampler2D dist_map : filter_linear, repeat_disable, hint_default_white;
uniform vec4 map_rect = vec4(-50.0, -50.0, 100.0, 100.0);
uniform vec4 rings[8]; // xz, radius, on: ripples round legs and posts

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float n1 = texture(brush_tex, p * vec2(0.09, 0.21) + vec2(t * 0.008, t * 0.013)).g - 0.5;
	float n2 = texture(brush_tex, p * vec2(0.23, 0.37) - vec2(t * 0.011, t * 0.007)).g - 0.5;
	vec3 n = normalize(vec3((n1 + n2 * 0.6) * 0.16, 1.0, (n1 * 0.7 - n2) * 0.16));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 r = reflect(-v, n);
	float fres = pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 3.0);
	vec3 col = mix(deep.rgb, sheen.rgb, fres);
	// flat painted streaks of sky and dark, stretched across the view
	float s = texture(brush_tex, p * vec2(0.055, 0.22) + vec2(n2 * 0.06, t * 0.006)).r + n1 * 0.25;
	col = mix(col, sheen.rgb, smoothstep(0.6, 0.62, s) * 0.4 * streaks);
	col *= 1.0 - smoothstep(0.4, 0.38, s) * 0.28 * streaks;

	if (light_from.w > 0.5) { // the sun reaches it in places
		vec3 at = (wpos + vec3(0.0, 0.7, 0.0) - light_from.xyz) * light_size.xyz;
		float sun = clamp(at.x, 0.0, 1.0) == at.x && clamp(at.z, 0.0, 1.0) == at.z ? texture(light_much, clamp(at, vec3(0.004), vec3(0.996))).a : 1.0;
		sun = smoothstep(0.35, 0.65, sun + n1 * 0.5) * cloud(wpos);
		col *= mix(0.85, 1.9, sun);
		col += (sheen.rgb * 0.7 + haze_col.rgb * 0.08) * sun * (0.05 + 0.5 * smoothstep(0.60, 0.66, s + n2 * 0.3));
	}

	if (cart_on > 0.0) {
		vec3 to = cart_pos - wpos;
		// a broken column of light under the cart, as a mirror would place it
		float along = dot(normalize(r.xz), normalize(to.xz));
		float side = acos(clamp(along, -1.0, 1.0)) * length(to.xz) + (n1 + n2) * 1.1;
		float up = atan(r.y, length(r.xz)) - atan(to.y, length(to.xz)) + (n1 - n2) * 0.25;
		float m = length(vec2(side / 1.0, up / 0.16));
		float near = 1.0 - smoothstep(7.0, 24.0, length(to.xz));
		col = mix(col, warm.rgb, (smoothstep(1.3, 1.2, m) * 0.22 + smoothstep(0.6, 0.55, m) * 0.35) * near * cart_on);
		col += warm.rgb * 0.012 * (1.0 - smoothstep(2.0, 8.0, length(to.xz)));
	}

	float d = texture(dist_map, (p - map_rect.xy) / map_rect.zw).r * 4.0;
	for (int i = 0; i < 8; i++) {
		if (rings[i].w > 0.0) {
			float e = abs(length(p - rings[i].xy) - rings[i].z + sin(t * 1.4 + float(i)) * 0.04);
			d = min(d, e + 0.16);
		}
	}
	float wob = texture(brush_tex, p * 0.31 + vec2(t * 0.012, 0.0)).g;
	float blob = texture(brush_tex, p * 0.13 - vec2(0.0, t * 0.009)).r;
	float edge = 1.0 - smoothstep(0.0, 0.02, d - 0.1 - clamp(wob - 0.45, 0.0, 1.0) * 1.0);
	float ring = smoothstep(0.035, 0.0, abs(d - 0.55 - (wob - 0.5) * 0.9)) * step(0.6, blob);
	float islands = step(0.74, wob) * step(0.55, blob) * (1.0 - smoothstep(0.7, 1.5, d));
	float fm = max(edge * step(0.42, blob), max(ring, islands));
	col = mix(col, foam.rgb, fm);
	ALBEDO = col;
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = f;
}
