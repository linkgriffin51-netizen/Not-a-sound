// The retro surface shader shared by the six psx_* shaders (tech.md section 8; level_art.md B1.3, B1.4, B2).
// A .gdshader sets `shader_type spatial;`, its render_mode and optionally PSX_UNLIT / PSX_BLEND, then
// includes this file. Uniform names are part of the contract with the material library.

// Texture: nearest, repeat, no mipmaps. A material without a texture samples white.
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_nearest, repeat_enable;
// Multiplies the texture (and the vertex / particle COLOR). Alpha is used by the blended variants.
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// 0 mesh: the mesh's own UVs. 1 world: UVs from world position. 2 box: fract(UV * (3, 2)) per BoxMesh face.
uniform int uv_mode : hint_range(0, 2) = 0;
// uv_mode 1 only: UV units per metre (0.5 for a 64 px texture at 32 px/m, 1.0 for a 32 px one).
uniform float tiles_per_metre = 0.5;
// Wall grime: darkens toward both ends of grime_range (world y): bottom 0.4 m and top 0.3 m. 0 = off.
uniform float grime_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 grime_range = vec2(0.0, 2.6);
// Hard cut-out: discard below this alpha. 0 = off. ALPHA is not written, so it stays in the opaque pass.
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.0;
// Vertex snap grid in rows; 0 = use the global psx_snap_rows.
uniform float snap_rows = 0.0;
// Lit variants: this fraction of the surface colour is added as emission (viewmodels: 0.06).
uniform float min_light : hint_range(0.0, 1.0) = 0.0;
// One atlas cell: offset x, y, scale x, y. Set per mesh with instance_shader_parameters/uv_rect.
instance uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);

global uniform float psx_snap_rows;
global uniform float psx_affine_amount;

varying vec3 psx_world_pos;
varying vec3 psx_world_normal;
varying vec3 psx_affine_uv;

void vertex() {
	psx_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	psx_world_normal = MODEL_NORMAL_MATRIX * NORMAL;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// UV * w and w, interpolated perspective-correctly, divide back to screen-linear (affine) UVs.
	psx_affine_uv = vec3(UV * clip.w, clip.w);
	float rows = snap_rows > 0.0 ? snap_rows : psx_snap_rows;
	if (clip.w > 0.0 && rows > 0.0 && VIEWPORT_SIZE.x > 0.0 && VIEWPORT_SIZE.y > 0.0) {
		// Square cells: `rows` down the screen, rows * aspect across. NDC spans 2 units.
		vec2 half_cells = vec2(rows * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, rows) * 0.5;
		vec2 ndc = clip.xy / clip.w;
		clip.xy = round(ndc * half_cells) / half_cells * clip.w;
	}
	POSITION = clip;
}

vec2 psx_uv(vec2 mesh_uv) {
	vec2 uv;
	if (uv_mode == 1) {
		vec3 n = abs(psx_world_normal);
		vec3 p = psx_world_pos;
		if (n.y >= n.x && n.y >= n.z) {
			uv = p.xz;
		} else if (n.x >= n.z) {
			uv = vec2(p.z, -p.y);
		} else {
			uv = vec2(p.x, -p.y);
		}
		uv *= tiles_per_metre;
	} else {
		vec2 affine = psx_affine_uv.xy / max(psx_affine_uv.z, 0.0001);
		uv = mix(mesh_uv, affine, psx_affine_amount);
		if (uv_mode == 2) {
			uv = fract(uv * vec2(3.0, 2.0));
		}
	}
	return uv_rect.xy + uv * uv_rect.zw;
}

vec3 psx_srgb_to_linear(vec3 c) {
	vec3 low = c * (1.0 / 12.92);
	vec3 high = pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4));
	return mix(high, low, vec3(lessThan(c, vec3(0.04045))));
}

void fragment() {
	vec4 col = texture(albedo_texture, psx_uv(UV)) * tint;
	// Vertex / particle colour is stored as sRGB (an FxBurst's speck colour); the texture and tint are
	// already linear through source_color.
	col *= vec4(psx_srgb_to_linear(COLOR.rgb), COLOR.a);
	if (col.a < alpha_cut) {
		discard;
	}
	if (grime_amount > 0.0) {
		float y = psx_world_pos.y;
		float bottom = 1.0 - clamp((y - grime_range.x) / 0.4, 0.0, 1.0);
		float top = 1.0 - clamp((grime_range.y - y) / 0.3, 0.0, 1.0);
		// Darken by grime_amount in display terms (squared ~ the sRGB curve).
		float keep = 1.0 - grime_amount * max(bottom, top);
		col.rgb *= keep * keep;
	}
	ALBEDO = col.rgb;
#ifndef PSX_UNLIT
	EMISSION = col.rgb * min_light;
#endif
#ifdef PSX_BLEND
	ALPHA = col.a;
#endif
}
