// Lit, alpha-blended, both faces. Flag: blend (window glass).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, blend_mix;

#define PSX_BLEND
#include "psx_common.gdshaderinc"
