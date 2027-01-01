// A sheet of cloth out of a picture: a row per moment, a dot per point.
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform int points = 46;
uniform vec3 low = vec3(0.0);
uniform vec3 span = vec3(1.0);
uniform vec3 at = vec3(0.0); // which row while it blows, which while it is pulled, how much of the second

vec3 dot_at(int i, float row) {
	int r = int(row);
	vec3 a = texelFetch(sheet, ivec2(i, r), 0).rgb;
	return fract(row) > 0.0 ? mix(a, texelFetch(sheet, ivec2(i, r + 1), 0).rgb, fract(row)) : a;
}

vec3 point(ivec2 p) {
	p = clamp(p, ivec2(0), ivec2(points - 1));
	int i = p.y * points + p.x;
	vec3 a = at.z < 1.0 ? dot_at(i, at.x) : vec3(0.0);
	return low + span * (at.z > 0.0 ? mix(a, dot_at(i, at.y), at.z) : a);
}

vec3 normal_at(ivec2 p) {
	vec3 x = point(p + ivec2(1, 0)) - point(p - ivec2(1, 0));
	vec3 y = point(p + ivec2(0, 1)) - point(p - ivec2(0, 1));
	vec3 n = cross(y, x);
	return length(n) > 1e-7 ? normalize(n) : vec3(0.0, 1.0, 0.0);
}
