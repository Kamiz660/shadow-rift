shader_type canvas_item;

uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform float blur_radius : hint_range(0.0, 4.0) = 0.0;
uniform float dim_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_radius;
	vec4 sum = texture(TEXTURE, UV) * 0.24;
	sum += texture(TEXTURE, UV + vec2(px.x, 0.0)) * 0.12;
	sum += texture(TEXTURE, UV - vec2(px.x, 0.0)) * 0.12;
	sum += texture(TEXTURE, UV + vec2(0.0, px.y)) * 0.12;
	sum += texture(TEXTURE, UV - vec2(0.0, px.y)) * 0.12;
	sum += texture(TEXTURE, UV + vec2(px.x, px.y)) * 0.07;
	sum += texture(TEXTURE, UV + vec2(-px.x, px.y)) * 0.07;
	sum += texture(TEXTURE, UV + vec2(px.x, -px.y)) * 0.07;
	sum += texture(TEXTURE, UV + vec2(-px.x, -px.y)) * 0.07;

	float lum = dot(sum.rgb, vec3(0.299, 0.587, 0.114));
	vec3 mono = vec3(lum);
	vec3 rgb = mix(sum.rgb, mono, desaturate) * (1.0 - dim_amount);
	COLOR = vec4(rgb, sum.a);
}
