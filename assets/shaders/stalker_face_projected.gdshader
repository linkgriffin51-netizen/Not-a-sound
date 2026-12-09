// The stalker's face: the face texture projected straight onto the front of its head along the head's
// own axis (mesh x across, mesh z up), so it follows the egg shape; everything outside the face is black.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D face_texture : source_color, hint_default_black, filter_nearest;
// Half the face's width and height in mesh units (the head mesh's own x and z).
uniform vec2 face_half_size = vec2(0.085, 0.06);
// Offset of the face centre in mesh units (x across, z up).
uniform vec2 face_offset = vec2(0.0, 0.0);
uniform vec4 head_color : source_color = vec4(0.0196, 0.0235, 0.0314, 1.0);
// The face glows by itself, so it can be seen in the dark before anything around it: its colour times
// this is added as emission (0 = lit only by the lights around it). Only the face glows, not the head.
uniform float face_glow : hint_range(0.0, 8.0) = 3.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 uv = vec2(
		0.5 + (local_pos.x - face_offset.x) / (2.0 * face_half_size.x),
		0.5 - (local_pos.z - face_offset.y) / (2.0 * face_half_size.y)
	);
	vec3 col = head_color.rgb;
	vec3 glow = vec3(0.0);
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		vec3 face = texture(face_texture, uv).rgb;
		col = max(face, head_color.rgb);
		glow = face * face_glow;
	}
	ALBEDO = col;
	EMISSION = glow;
}
