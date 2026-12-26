// The surface shader for OTHER characters: it marks the stencil so the rim pass only draws
// around the outside of the whole figure.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
stencil_mode write, compare_always, 1;
#define CAST_PUSH 0.055
#define FADES_NEAR
instance uniform float figure = 0.0; // 1: a person, who fades when they walk through your eyes
#include "surface_body.gdshaderinc"
