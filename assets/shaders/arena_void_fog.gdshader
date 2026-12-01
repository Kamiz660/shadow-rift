shader_type canvas_item;

// Style B: Reactive Atmospheric Void floor shader (Areas 3-5 & Dev Style B).
// Dual-octave drifting shadow fog with aspect-correct impact ripples triggered
// by Rift Dagger blinks, Mark pops, and Blade Storm bursts, plus a soft player aura.

uniform sampler2D fog_noise : repeat_enable, filter_linear;
uniform sampler2D detail_noise : repeat_enable, filter_linear;
uniform vec4 floor_color : source_color = vec4(0.06, 0.04, 0.07, 1.0);
uniform vec4 grid_color : source_color = vec4(0.16, 0.09, 0.18, 1.0);
uniform vec4 accent_color : source_color = vec4(0.95, 0.25, 0.37, 1.0);
uniform vec4 border_color : source_color = vec4(0.98, 0.44, 0.52, 1.0);
uniform vec2 arena_aspect = vec2(2.36065, 1.0);
uniform vec2 player_uv = vec2(0.5, 0.5);
// xy = UV origin, z = age (0..1), w = strength (0..1)
uniform vec4 ripples[4];

void fragment() {
	vec2 world_uv = UV * vec2(arena_aspect.x, 1.0);

	// Dual-octave swirling abyssal mist
	vec2 uv_a = world_uv * 0.85 + vec2(TIME * 0.022, -TIME * 0.015);
	vec2 uv_b = world_uv * 1.75 + vec2(-TIME * 0.031, TIME * 0.024);
	float mist_a = texture(fog_noise, uv_a).r;
	float mist_b = texture(detail_noise, uv_b).r;
	float nebula = smoothstep(0.35, 0.82, mist_a * 0.62 + mist_b * 0.38);

	// Faint etched arcane lattice (recessed beneath mist)
	vec2 grid_scaled = world_uv * 7.625;
	vec2 gv = abs(fract(grid_scaled - 0.5) - 0.5) / fwidth(grid_scaled);
	float grid_line = 1.0 - clamp(min(gv.x, gv.y), 0.0, 1.0);

	// Dynamic expanding ripple rings from combat events
	float ripple_glow = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 rp = ripples[i];
		if (rp.w > 0.001) {
			float dist = length((UV - rp.xy) * vec2(arena_aspect.x, 1.0));
			float radius = mix(0.03, 0.65, rp.z);
			float ring = exp(-pow((dist - radius) * 26.0, 2.0));
			float fade = (1.0 - rp.z) * (1.0 - rp.z);
			ripple_glow += ring * fade * rp.w;
		}
	}

	// Player void-step aura
	float player_d = length((UV - player_uv) * vec2(arena_aspect.x, 1.0));
	float aura = smoothstep(0.28, 0.0, player_d) * (0.10 + 0.04 * mist_b);

	// Perimeter vignette to anchor eyes inside arena
	float edge = length((UV - vec2(0.5)) * vec2(1.0, 0.88));
	float vignette = smoothstep(0.78, 0.16, edge);

	vec3 col = floor_color.rgb * (0.78 + 0.25 * mist_a);
	col = mix(col, grid_color.rgb * 0.85, nebula * 0.32);
	col += grid_color.rgb * grid_line * 0.22;
	col += accent_color.rgb * (aura + nebula * 0.06);
	col += mix(border_color.rgb, accent_color.rgb, 0.5) * clamp(ripple_glow, 0.0, 0.85) * 0.42;
	col *= mix(0.70, 1.08, vignette);

	COLOR = vec4(col, 1.0);
}
