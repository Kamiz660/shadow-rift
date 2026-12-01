shader_type canvas_item;

// Skin 3: Void Ronin procedural noise cloak shader.
// Scrolls FastNoiseLite mist textures across textured Polygon2D cloak geometry,
// with shimmering crimson-violet arcane hem glow and dissolve support.

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cloak_base : source_color = vec4(0.07, 0.05, 0.13, 1.0);
uniform vec4 cloak_vein : source_color = vec4(0.58, 0.22, 0.92, 1.0);
uniform vec4 hem_glow : source_color = vec4(0.16, 0.85, 0.95, 1.0);

varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec2 nuv = v_local * 0.025 + vec2(TIME * 0.16, -TIME * 0.11);
	float n1 = texture(noise_tex, nuv).r;
	float n2 = texture(noise_tex, v_local * 0.045 - vec2(TIME * 0.12, TIME * 0.08)).r;
	float mist = smoothstep(0.32, 0.82, n1 * 0.6 + n2 * 0.4);

	if (dissolve_amount > 0.001) {
		if (n1 < dissolve_amount) {
			discard;
		}
	}

	float dist = clamp(length(v_local) / 20.0, 0.0, 1.0);
	vec3 col = mix(cloak_base.rgb, cloak_vein.rgb, mist * 0.65);
	col += hem_glow.rgb * smoothstep(0.65, 1.0, dist) * (0.45 + 0.35 * mist);
	col = mix(col, vec3(0.99, 0.64, 0.69), flash_amount);
	COLOR = vec4(col, COLOR.a);
}
