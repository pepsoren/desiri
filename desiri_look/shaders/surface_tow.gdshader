// The surface shader for a cloth pulled behind an airship and all that hangs on it.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "tow.gdshaderinc"
#define TOWED
#include "surface_body.gdshaderinc"
