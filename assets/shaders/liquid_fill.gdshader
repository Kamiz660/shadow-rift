shader_type canvas_item;

uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;
uniform vec4 liquid_color : source_color = vec4(0.55, 0.36, 0.96, 0.55);
uniform vec4 foam_color : source_color = vec4(0.85, 0.72, 1.0, 0.9);
uniform float time_sec = 0.0;

void fragment() {
	// UV.y = 0 at top, 1 at bottom -> invert so 0 fill is bottom, 1 fill is top
	float y_from_bottom = 1.0 - UV.y;
	float wave = sin(UV.x * 11.0 + time_sec * 4.5) * 0.025 + cos(UV.x * 7.0 - time_sec * 3.1) * 0.015;
	float surface = fill_ratio + wave * step(0.01, fill_ratio) * step(fill_ratio, 0.99);

	if (y_from_bottom <= surface) {
		float dist_to_top = surface - y_from_bottom;
		float foam = smoothstep(0.045, 0.0, dist_to_top) * step(fill_ratio, 0.99);
		vec4 col = mix(liquid_color, foam_color, foam);
		// Subtle vertical glow gradient inside liquid
		col.rgb *= mix(0.82, 1.18, y_from_bottom);
		COLOR = col;
	} else {
		COLOR = vec4(0.0);
	}
}
