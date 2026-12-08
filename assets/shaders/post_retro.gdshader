// The world view's colour pass (tech.md section 8; level_art.md B2.1 step 3, B2.2): a fixed 4 x 4 Bayer
// threshold of one colour step x dither_strength, then each channel quantised to color_levels steps.
// Locked to internal pixels (the viewport texture's own pixels), not animated. Two uniforms, nothing else.
shader_type canvas_item;

uniform int color_levels = 32;
uniform float dither_strength = 1.0;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	float threshold = (BAYER[(p.y & 3) * 4 + (p.x & 3)] + 0.5) / 16.0 - 0.5;
	float steps = float(max(color_levels - 1, 1));
	c.rgb = clamp(floor(c.rgb * steps + 0.5 + threshold * dither_strength) / steps, 0.0, 1.0);
	COLOR = vec4(c.rgb, 1.0);
}
