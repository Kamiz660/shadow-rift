shader_type canvas_item;

uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	float stripe = sin(UV.y * 140.0 + time_sec * 42.0);
	float band = step(0.86, fract(sin(floor(UV.y * 28.0) * 12.9898 + floor(time_sec * 24.0)) * 43758.5453));
	float flash = glitch_strength * (0.14 * band + 0.04 * stripe);
	vec3 col = mix(vec3(0.03, 0.03, 0.05), vec3(0.75, 0.08, 0.16), clamp(flash, 0.0, 0.45));
	COLOR = vec4(col, 0.82 + 0.1 * glitch_strength);
}
