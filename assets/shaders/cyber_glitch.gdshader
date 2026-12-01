shader_type canvas_item;

uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	float row = floor(UV.y * 26.0);
	float rnd = fract(sin(row * 127.1 + floor(time_sec * 32.0) * 311.7) * 43758.5453);
	float slice_mask = step(0.72, rnd) * glitch_amount;
	float x_shift = (rnd - 0.5) * 0.14 * slice_mask;

	vec2 uv_r = vec2(clamp(UV.x + x_shift + 0.012 * glitch_amount, 0.0, 1.0), UV.y);
	vec2 uv_g = vec2(clamp(UV.x + x_shift, 0.0, 1.0), UV.y);
	vec2 uv_b = vec2(clamp(UV.x + x_shift - 0.012 * glitch_amount, 0.0, 1.0), UV.y);

	float r = texture(TEXTURE, uv_r).r;
	float g = texture(TEXTURE, uv_g).g;
	float b = texture(TEXTURE, uv_b).b;
	float a = max(texture(TEXTURE, uv_g).a, max(texture(TEXTURE, uv_r).a, texture(TEXTURE, uv_b).a) * 0.75);

	// Subtle horizontal cyber scanline when glitching
	float scan = 1.0 - 0.18 * glitch_amount * step(0.5, fract(UV.y * 45.0));
	COLOR = vec4(r * scan, g * scan, b * scan, a);
}
