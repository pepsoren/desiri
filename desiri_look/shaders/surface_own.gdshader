// The surface shader for your OWN hands and gun. It marks the stencil like a person's, so that nothing drawn
// on the ground (a warning, the cart's ring) is ever painted on them.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
stencil_mode write, compare_always, 1;
#include "surface_body.gdshaderinc"
