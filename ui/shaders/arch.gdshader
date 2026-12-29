shader_type canvas_item;
// A picture cut to a doorway or a disc with a smooth edge: `corner` rounds the top two, `foot` the bottom two.

uniform vec2 box = vec2(1.0);
uniform float corner = 0.0;
uniform float foot = 0.0;
uniform float gray = 0.0;
uniform float bright = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = at - box * 0.5;
	float r = p.y < 0.0 ? corner : foot;
	vec2 q = abs(p) - (box * 0.5 - r);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
	COLOR.a *= clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722))), gray) * bright;
}
