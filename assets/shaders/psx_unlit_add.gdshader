// Unshaded, additive, both faces. Flag: add (muzzle flash).
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;

#define PSX_UNLIT
#define PSX_BLEND
#include "psx_common.gdshaderinc"
