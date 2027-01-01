shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// One of the game's places out of focus, all the way at the back.
uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform float bright = 0.6;
uniform float zoom = 1.0;
uniform vec2 move = vec2(0.0); // up is more
varying vec2 u;

void vertex() {
	u = VERTEX.xy * 0.5 + 0.5;
	POSITION = vec4(VERTEX.x, -VERTEX.y, 0.0, 1.0); // up is down here
}

void fragment() {
	vec2 q = (u - 0.5) * 0.92 / zoom + 0.5 + move;
	vec3 c = texture(picture, vec2(q.x, 1.0 - q.y)).rgb * bright * vec3(1.0, 0.96, 0.9);
	vec3 teal = vec3(0.0037, 0.0144, 0.0185);
	float v = smoothstep(0.25, 1.0, length((u - 0.5) * vec2(1.25, 1.05)));
	c = mix(c, teal, 0.34 + 0.6 * v);
	ALBEDO = mix(c, teal, smoothstep(0.72, 1.0, u.y) * 0.55);
}
