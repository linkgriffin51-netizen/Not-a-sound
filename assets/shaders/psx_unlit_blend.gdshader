// Unshaded, alpha-blended, both faces. Flags: unlit + blend (rain, light strip, light spill).
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

#define PSX_UNLIT
#define PSX_BLEND
#include "psx_common.gdshaderinc"
