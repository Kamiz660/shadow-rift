shader_type canvas_item;

// Skin 2: Spectral Hologram shader (scanlines, chromatic glitch bands, hologram rim glow).
// Operates in local vertex coordinates so procedural _draw() geometry renders crisp at any zoom.

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 holo_primary : source_color = vec4(0.15, 0.92, 0.98, 1.0);
uniform vec4 holo_secondary : source_color = vec4(0.68, 0.36, 0.98, 1.0);

varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
	float glitch_band = sin(floor(VERTEX.y * 0.35) * 19.0 + floor(TIME * 14.0) * 7.3);
	float trigger = step(0.92, fract(sin(floor(TIME * 6.0) * 43.1) * 19.7));
	VERTEX.x += glitch_band * trigger * 3.2;
}

void fragment() {
	vec4 base = COLOR;
	if (dissolve_amount > 0.001) {
		float dn = texture(noise_tex, v_local * 0.035 + vec2(0.5)).r;
		if (dn < dissolve_amount) {
			discard;
		}
	}
	float scan = 0.78 + 0.22 * sin(v_local.y * 1.75 - TIME * 14.0);
	float flicker = 0.92 + 0.08 * sin(TIME * 28.0 + v_local.x * 0.25);
	float rad = clamp(length(v_local) / 18.0, 0.0, 1.0);
	vec3 tint = mix(holo_primary.rgb, holo_secondary.rgb, rad * 0.65);

	vec3 col = mix(base.rgb, tint, 0.55) * scan * flicker;
	col += tint * (0.28 + 0.25 * pow(rad, 1.8));
	col = mix(col, vec3(0.99, 0.64, 0.69), flash_amount);
	float alpha = base.a * clamp(0.72 + 0.28 * scan, 0.48, 0.96);
	COLOR = vec4(col, alpha);
}
