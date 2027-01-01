// R: big blotches, G: finer grain. Tiles.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;

vec2 noise2(vec2 uv) {
	return textureLod(noise_tex, uv, 0.0).rg;
}

float brushed(vec3 p, vec3 n) {
	vec3 w = abs(n);
	w = w * w * w;
	w /= w.x + w.y + w.z + 1e-5;
	mat2 slant = mat2(vec2(0.82, 0.57), vec2(-1.14, 1.64));
	vec2 v = texture(noise_tex, slant * p.zy).rg * w.x + texture(noise_tex, slant * p.xz).rg * w.y + texture(noise_tex, slant * p.xy).rg * w.z;
	return clamp(v.r + (v.g - 0.5) * 0.22, 0.0, 1.0);
}
