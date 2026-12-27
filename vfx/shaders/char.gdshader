// Azza's black fire: black inside a thin, white-hot, slightly jagged edge. The edge is where the surface
// turns away from the eye, torn by noise that moves as drawn flame does.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "ink.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.02, 0.015, 0.03, 1.0);
uniform vec4 lip : source_color = vec4(1.0, 0.945, 0.79, 1.0);
uniform float edge = 0.34; // how much of the turned-away surface is edge
uniform float jag = 0.1; // how far the surface flickers, in the mesh's own units
instance uniform float age = 0.0; // 0 whole .. 1 eaten away
instance uniform float seed = 0.0;

varying vec3 wpos;

void vertex() {
	float t = drawn(now);
	float n = textureLod(noise_tex, vec2(UV.x * 3.0 + seed, UV.y * 2.0 + t * 0.9), 0.0).r;
	VERTEX += NORMAL * (n - 0.45) * jag * 2.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, vec2(UV.x * 4.0 + seed * 3.0, UV.y * 3.0 + drawn(now) * 0.7)).r;
	if (n < age * 1.15 - 0.08) {
		discard;
	}
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = 1.0 - step(edge, facing + (n - 0.5) * 0.45);
	float eaten = (1.0 - step(age * 1.15 + 0.01, n)) * step(0.01, age);
	ALBEDO = mix(tint.rgb, lip.rgb * 1.35, max(rim, eaten));
	FOG = air(wpos, CAMERA_POSITION_WORLD);
}
