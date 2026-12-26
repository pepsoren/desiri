// Every small flying shape, in one draw. An instance is written once, when it is born; where it is and how
// much is left of it follow from its age. The transform's columns carry plain numbers:
//   3: where from      0: velocity (m/s)      1: size at first, size at last, length for each metre of width
//   2: pull down (m/s2), drag, spin (rad/s)
//   custom: born, seconds, cell + share, mode (0 faces the eye, 1 points along its way, 2 lies on the floor)
//   colour alpha: heat, 0 smoke lit from the upper left, up to 1 mostly pale heart
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, alpha_to_coverage;
#include "bits_body.gdshaderinc"
