// Shared by every look shader: brush noise and the layered coloured fog.
// The globals are registered by src/look.gd (Look.setup) before any shader is loaded.
global uniform sampler2D brush_tex : filter_linear_mipmap, repeat_enable;
global uniform vec4 fog_near_col;
global uniform vec4 fog_far_col;
global uniform vec4 sky_top_col;
global uniform vec4 mist_col;
global uniform vec4 fog_shape; // start, density, near->far distance, max
global uniform vec4 mist_shape; // height, amount, start distance, unused
global uniform vec4 haze_col; // what the sun lights up in the air on its side; a: how much
global uniform vec4 haze_dir; // toward the sun; w: how much the clouds take of it where they pass
// The light that goes round this map (tools/light/bake.gd): how much, and where most of it comes from.
global uniform sampler3D light_much : filter_linear, repeat_disable;
global uniform sampler3D light_way : filter_linear, repeat_disable;
global uniform vec4 light_from; // the corner of the grid; w: 0 where a map has none
global uniform vec4 light_size; // 1 / metres; w: how far the sun throws sharp shadows
global uniform vec4 light_tint; // what it is multiplied by: shade is cooler here than in the world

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
	float toward = max(dot(dir, haze_dir.xyz), 0.0);
	col += haze_col.rgb * haze_col.a * toward * toward * toward;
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

// Whether the light of the place tells anything about a point. The stages of the menus stand far above it: they have their own.
bool known(vec3 p) {
	return light_from.w > 0.5 && p.y < light_from.y + 300.0;
}

// The light that reaches a point from everywhere but the sun and the lamps themselves. `plain`: where nothing is known.
// `sun`: the most of the sun that gets there: 1 near by, where its sharp shadows tell, and past them what the grid knows.
vec3 round_light(vec3 p, vec3 eye, vec3 n, float off, vec3 plain, out float sun) {
	sun = 1.0;
	if (!known(p)) {
		return plain;
	}
	vec3 at = (p + n * off - light_from.xyz) * light_size.xyz;
	vec3 out_ = max(abs(at - 0.5) - 0.5, vec3(0.0)) / light_size.xyz; // metres outside the grid
	at = clamp(at, vec3(0.004), vec3(0.996));
	vec4 grid = texture(light_much, at);
	vec3 much = grid.rgb;
	vec3 way = texture(light_way, at).rgb * 2.0 - 1.0;
	vec3 got = much * much * max(1.0 + 2.0 * dot(way, n), 0.14) * light_tint.rgb;
	float grey = dot(got, vec3(0.3, 0.6, 0.1));
	float cold = smoothstep(0.0, 0.9, (got.b - got.r) / max(grey, 0.001)); // deep shade is blue enough by itself
	got = max(mix(vec3(grey), got, mix(light_tint.w, 0.52, cold)), vec3(0.0)); // warm where it comes off sunlit stone, cold where from the sky
	float bright = dot(got, vec3(0.3, 0.6, 0.1)); // what is open is brighter, what is closed in darker, than it would be
	got *= clamp(pow(bright / 0.19, 0.70), 0.45, 2.2);
	got += vec3(0.085, 0.098, 0.108) * (1.0 - smoothstep(0.02, 0.16, dot(got, vec3(0.3, 0.6, 0.1))));
	got += vec3(0.012, 0.018, 0.026); // never quite black: one must see who stands there
	float beyond = smoothstep(0.5, 6.0, length(out_));
	float far = smoothstep(light_size.w * 0.74, light_size.w * 0.86 + 0.01, distance(p, eye));
	sun = mix(1.0, smoothstep(0.3, 0.7, grid.a), far * (1.0 - beyond));
	return mix(got, plain, beyond);
}

// Clouds pass before the sun: big slow patches with brushed edges, the same on walls, floors and people.
float cloud(vec3 p) {
	if (haze_dir.w <= 0.0 || p.y > 300.0) { // none over the stages of the menus
		return 1.0;
	}
	vec2 at = p.xz - haze_dir.xz / max(haze_dir.y, 0.2) * p.y; // where this ray of the sun comes from
	float big = texture(brush_tex, at * 0.0105 + vec2(TIME * 0.0011, TIME * 0.0006)).r;
	float edge = texture(brush_tex, at * 0.071).g - 0.5;
	return 1.0 - haze_dir.w * smoothstep(0.50, 0.40, big + edge * 0.09);
}
