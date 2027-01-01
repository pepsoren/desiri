shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_disabled;
#define OWN_VERTEX
#include "res://ui/crate/paint.gdshaderinc"
#include "res://ui/crate/tarp.gdshaderinc"

void vertex() {
	ivec2 p = ivec2(VERTEX.xy + 0.5);
	face = CUSTOM1;
	VERTEX = point(p);
	NORMAL = normal_at(p);
	own_at = VERTEX;
	own_n = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
