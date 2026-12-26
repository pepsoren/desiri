// surface_other.gdshader for iron that gets red-hot, as others see it.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
stencil_mode write, compare_always, 1;
#define CAST_PUSH 0.055
#define FADES_NEAR
#define HEATS
instance uniform float figure = 0.0; // as in surface_other.gdshader
#include "surface_body.gdshaderinc"
