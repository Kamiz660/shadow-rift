shader_type canvas_item;

// Hit-flash + procedural pixel dissolve shader for EnemyVisuals body layer.
// Uses vertex local coordinates so articulated vector enemies dissolve cleanly
// in GL Compatibility without sprite UVs.

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.90, 0.92, 1.0);
uniform vec4 edge_color : source_color = vec4(0.98, 0.28, 0.48, 1.0);

varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec4 base = COLOR;
	if (dissolve_amount > 0.001) {
		float n = texture(noise_tex, v_local * 0.036 + vec2(0.5)).r;
		if (n < dissolve_amount) {
			discard;
		}
		float edge = smoothstep(dissolve_amount, dissolve_amount + 0.16, n);
		base.rgb = mix(edge_color.rgb * 1.45, base.rgb, edge);
	}
	base.rgb = mix(base.rgb, flash_color.rgb, flash_amount);
	COLOR = base;
}
