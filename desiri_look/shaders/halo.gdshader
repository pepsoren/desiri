// The glow in the damp air round a lamp. Turned to the eye.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.56, 0.94, 0.78, 1.0);
uniform float strength = 0.34;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec4 lamp; // where the lamp is on the screen
varying flat float deep; // and how far into it

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(mid, 1.0);
	lamp = PROJECTION_MATRIX * v;
	deep = -v.z;
	vec3 to = CAMERA_POSITION_WORLD - mid;
	float far = max(length(to), 0.01);
	float near = min(1.6, far * 0.5); // well before the lamp and as much smaller, so the wall it hangs on does not cut it
	mid += to / far * near;
	float small = 1.0 - near / far;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mid + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * small, 1.0)).xyz;
}

float seen(vec2 uv, mat4 inv, float slack) { // is nothing nearer than the lamp here
	vec4 p = inv * vec4(uv * 2.0 - 1.0, textureLod(depth, uv, 0.0).r, 1.0);
	return smoothstep(slack, slack * 0.6, deep + p.z / p.w);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 2.6) + 0.5 * pow(max(1.0 - d * 3.2, 0.0), 2.0);
	// A lamp behind a wall must not shine through it: the eye has to see the lamp itself.
	float open = 0.0;
	vec2 at = lamp.xy / max(lamp.w, 0.001) * 0.5 + 0.5;
	if (lamp.w > 0.05 && all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) {
		vec2 r = vec2(PROJECTION_MATRIX[0][0], abs(PROJECTION_MATRIX[1][1])) * 0.5 / lamp.w * 0.14;
		open = (seen(at, INV_PROJECTION_MATRIX, 0.5) * 2.0
			+ seen(at + vec2(r.x, 0.0), INV_PROJECTION_MATRIX, 0.5) + seen(at - vec2(r.x, 0.0), INV_PROJECTION_MATRIX, 0.5)
			+ seen(at + vec2(0.0, r.y), INV_PROJECTION_MATRIX, 0.5) + seen(at - vec2(0.0, r.y), INV_PROJECTION_MATRIX, 0.5)) / 6.0;
	} else { // the lamp is off the screen: only what is not before it
		open = seen(SCREEN_UV, INV_PROJECTION_MATRIX, 0.5);
	}
	ALBEDO = tint.rgb * a * strength * open;
}
