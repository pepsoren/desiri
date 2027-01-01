shader_type canvas_item;
// A figure that stands before a picture: its soft shadow behind it, and the whole coming in.

uniform float seen = 1.0;

void fragment() {
	vec4 it = texture(TEXTURE, UV);
	vec2 step_by = TEXTURE_PIXEL_SIZE * 7.0;
	float a = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			a += texture(TEXTURE, UV + vec2(float(x), float(y)) * step_by - vec2(0.0, 6.0) * TEXTURE_PIXEL_SIZE).a;
		}
	}
	vec4 under = vec4(0.02, 0.055, 0.067, a / 9.0 * 0.38);
	float all = it.a + under.a * (1.0 - it.a);
	COLOR = vec4(mix(under.rgb, it.rgb, it.a), all * seen);
}
