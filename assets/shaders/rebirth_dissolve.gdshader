shader_type canvas_item;

// Procedural pixel-dissolve + hit-flash shader for Cyber-Ninja and Rebirth arrival.
// Uses vertex local position so _draw() polygons dissolve cleanly at any scale.

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.99, 0.64, 0.69, 1.0);
uniform vec4 edge_color : source_color = vec4(0.13, 0.88, 0.98, 1.0);

varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec4 base = COLOR;
	if (dissolve_amount > 0.001) {
		float n = texture(noise_tex, v_local * 0.032 + vec2(0.5)).r;
		float edge = smoothstep(dissolve_amount - 0.14, dissolve_amount, n);
		if (n < dissolve_amount) {
			discard;
		}
		float rim = 1.0 - edge;
		base.rgb = mix(base.rgb, edge_color.rgb * 1.4, rim * 0.9);
	}
	base.rgb = mix(base.rgb, flash_color.rgb, flash_amount);
	COLOR = base;
}
