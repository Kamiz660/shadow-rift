shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 danger_color : source_color = vec4(0.88, 0.14, 0.24, 1.0);

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float dist = length(centered * vec2(0.85, 1.0));
	float edge = smoothstep(0.55, 1.25, dist);
	COLOR = vec4(danger_color.rgb, edge * intensity * 0.65);
}
