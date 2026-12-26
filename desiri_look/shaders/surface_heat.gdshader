// surface.gdshader for iron that gets red-hot, in the player's own view.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define HEATS
#include "surface_body.gdshaderinc"
