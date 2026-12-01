shader_type canvas_item;

// Style A: Textured Cyber-Obsidian floor shader (Areas 1-2 & Dev Style A).
// Combines seamless cellular stone facets with recessed circuit channels,
// subtle scan-line energy waves, and low-luminance edge framing so combat
// telegraphs remain high-contrast.

uniform sampler2D cell_noise : repeat_enable, filter_linear;
uniform sampler2D detail_noise : repeat_enable, filter_linear;
uniform vec4 floor_color : source_color = vec4(0.043, 0.051, 0.078, 1.0);
uniform vec4 grid_color : source_color = vec4(0.098, 0.125, 0.20, 1.0);
uniform vec4 accent_color : source_color = vec4(0.133, 0.827, 0.933, 1.0);
uniform vec4 border_color : source_color = vec4(0.220, 0.741, 0.973, 1.0);
uniform vec2 arena_aspect = vec2(2.36065, 1.0);
uniform float pulse_strength = 0.0;
uniform vec2 player_uv = vec2(0.5, 0.5);

void fragment() {
	vec2 world_uv = UV * vec2(arena_aspect.x, 1.0);

	// Procedural obsidian slab micro-variation + fractured crystal seams
	float cells = texture(cell_noise, world_uv * 1.15).r;
	float micro = texture(detail_noise, world_uv * 2.8).r;
	float bevel_seam = 1.0 - smoothstep(0.015, 0.065, cells);

	// Crisp tactical grid (matches 64px rhythm while staying recessed)
	vec2 grid_scaled = world_uv * 7.625;
	vec2 gv = abs(fract(grid_scaled - 0.5) - 0.5) / fwidth(grid_scaled);
	float major_line = 1.0 - clamp(min(gv.x, gv.y), 0.0, 1.0);

	vec2 sub_scaled = world_uv * 15.25;
	vec2 sgv = abs(fract(sub_scaled - 0.5) - 0.5) / fwidth(sub_scaled);
	float minor_line = 1.0 - clamp(min(sgv.x, sgv.y), 0.0, 1.0);

	// Travelling cyber-conduit pulse wave across floor seams
	float sweep = 0.5 + 0.5 * sin(world_uv.x * 3.1 - TIME * 1.15 + micro * 1.2);
	float circuit_glow = bevel_seam * (0.20 + 0.35 * pow(sweep, 4.0) + pulse_strength * 0.6);

	// Radial edge vignette + subtle player footstep sheen
	vec2 centered = UV - vec2(0.5);
	float edge_dist = length(centered * vec2(1.0, 0.85));
	float vignette = smoothstep(0.76, 0.2, edge_dist);

	float player_d = length((UV - player_uv) * vec2(arena_aspect.x, 1.0));
	float feet_sheen = smoothstep(0.32, 0.0, player_d) * 0.08;

	vec3 col = floor_color.rgb * (0.82 + 0.24 * micro);
	col = mix(col, floor_color.rgb * 0.55, bevel_seam * 0.45);
	col += grid_color.rgb * minor_line * 0.16;
	col += grid_color.rgb * major_line * 0.38;
	col += mix(border_color.rgb, accent_color.rgb, 0.6) * circuit_glow * 0.22;
	col += accent_color.rgb * feet_sheen;
	col *= mix(0.76, 1.06, vignette);

	COLOR = vec4(col, 1.0);
}
