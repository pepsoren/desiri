// Shared by every look shader: brush noise and the layered coloured fog.
// The globals are registered by src/look.gd (Look.setup) before any shader is loaded.
global uniform sampler2D brush_tex : filter_linear_mipmap, repeat_enable;
global uniform vec4 fog_near_col;
global uniform vec4 fog_far_col;
global uniform vec4 sky_top_col;
global uniform vec4 mist_col;
global uniform vec4 fog_shape; // start, density, near->far distance, max
global uniform vec4 mist_shape; // height, amount, start distance, unused

// R: big blotches, G: finer grain
vec2 brush2(vec2 uv) {
	return texture(brush_tex, uv).rg;
}

// Triplanar brush value in 0..1, strokes slanted and stretched so edges look painted.
float brush(vec3 p, vec3 n) {
	vec3 w = abs(n);
	w = w * w * w;
	w /= (w.x + w.y + w.z);
	mat2 slant = mat2(vec2(0.82, 0.57), vec2(-1.14, 1.64));
	vec2 x = brush2(slant * p.zy);
	vec2 y = brush2(slant * p.xz);
	vec2 z = brush2(slant * p.xy);
	vec2 v = x * w.x + y * w.y + z * w.z;
	return clamp(v.r + (v.g - 0.5) * 0.22, 0.0, 1.0);
}

// Colour of the air in a given view direction (also the sky).
vec3 air_colour(vec3 dir) {
	float up = smoothstep(0.02, 0.55, dir.y);
	return mix(fog_far_col.rgb, sky_top_col.rgb, up);
}

// rgb: fog colour, a: amount. Distance layers: dark teal near, pale teal far, low mist on the water.
vec4 air_fog(vec3 wpos, vec3 cam) {
	vec3 d = wpos - cam;
	float dist = length(d);
	vec3 dir = d / max(dist, 0.001);
	float a = 1.0 - exp(-max(dist - fog_shape.x, 0.0) * fog_shape.y);
	a = min(a, fog_shape.w);
	vec3 col = mix(fog_near_col.rgb, air_colour(dir), smoothstep(fog_shape.x, fog_shape.z, dist));
	float mist = (1.0 - smoothstep(0.0, mist_shape.x, wpos.y)) * smoothstep(mist_shape.z, mist_shape.z * 3.0, dist) * mist_shape.y;
	col = mix(col, mist_col.rgb, mist * (1.0 - a * 0.5));
	return vec4(col, max(a, mist));
}

// Whoever passes through your eyes comes apart in specks, evenly, so they never hide the fight.
// `feet`: where the figure stands. True if this speck of it is gone.
bool too_near(vec2 spot, vec3 feet, vec3 eye, float gone, float whole) {
	float there = smoothstep(gone, whole, distance(feet.xz, eye.xz));
	return there < 1.0 && abs(eye.y - feet.y - 1.2) < 1.6 && there <= fract(52.9829189 * fract(dot(spot, vec2(0.06711056, 0.00583715))));
}
