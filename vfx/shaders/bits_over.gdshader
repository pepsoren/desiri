// The same shapes on top of everything: what is heard through walls.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, depth_test_disabled, depth_draw_never;
#define OVER
#include "bits_body.gdshaderinc"
