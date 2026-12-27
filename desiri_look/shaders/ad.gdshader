// The picture an airship carries. It gives its own light, so it reads in shade: a cloth in the wind (pole > 0),
// or a sign that hangs still.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"
#include "tow.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	if (pole > 0.0) {
		vec3 on = towed(VERTEX + vec3(0.0, 0.0, 0.2));
		VERTEX = towed(VERTEX);
		vec3 along = on - VERTEX;
		NORMAL = normalize(vec3(along.z, 0.0, -along.x)) * sign(NORMAL.x);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 col = texture(picture, UV).rgb;
	if (pole > 0.0) {
		col *= 0.80 + 0.16 * dot(normalize(wnrm), normalize(vec3(0.5, 0.35, 0.5)));
	} else {
		col *= 0.95;
	}
	ALBEDO = col;
	vec4 f = air_fog(wpos, CAMERA_POSITION_WORLD);
	FOG = vec4(f.rgb, f.a * 0.3);
}
