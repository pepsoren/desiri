shader_type canvas_item;
// Korda's Last reel over an enemy's own view: the colour drains out and edges come doubled, as on a worn
// copy of a tape. It only ever comes and goes smoothly: no flashing, nothing moving fast, and never black.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 here = texture(screen, SCREEN_UV).rgb;
	// a second copy a little to one side, further out the further from the middle, so the aim stays usable
	float off = amount * (0.004 + 0.010 * abs(SCREEN_UV.x - 0.5));
	vec3 there = texture(screen, SCREEN_UV + vec2(off, off * 0.35)).rgb;
	float a = dot(here, vec3(0.299, 0.587, 0.114));
	float b = dot(there, vec3(0.299, 0.587, 0.114));
	float grey = mix(a, b, 0.42);
	grey = grey * 0.86 + 0.07; // flat, a little lifted: dark places stay readable
	COLOR = vec4(mix(here, vec3(grey), amount), 1.0);
}
