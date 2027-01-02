shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D cloth_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloth_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 faction_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

void fragment() {
	float kind = floor(UV2.x * 4.0 + 0.5);
	float tile_id = min(kind, 3.0);
	if (kind > 3.5) { tile_id = 2.0; }
	vec2 tile = vec2(mod(tile_id, 2.0), floor(tile_id / 2.0));
	vec2 local_uv = mix(vec2(0.012), vec2(0.988), fract(UV));
	vec2 atlas_uv = (tile + local_uv) * 0.5;
	vec3 detail = texture(cloth_diff, atlas_uv).rgb;
	vec3 base = COLOR.rgb;
	vec3 linear_color = clamp(base * detail * 1.12, vec3(0.0), vec3(1.0));
	ALBEDO = OUTPUT_IS_SRGB ? pow(to_srgb(linear_color), vec3(1.12)) : linear_color;
	NORMAL_MAP = texture(cloth_nor, atlas_uv).rgb;
	NORMAL_MAP_DEPTH = kind > 3.5 ? 0.15 : 0.55;
	ROUGHNESS = kind > 3.5 ? 0.38 : (kind > 1.5 && kind < 2.5 ? 0.64 : 0.92);
	METALLIC = kind > 3.5 ? 0.72 : 0.0;
	SPECULAR = kind > 1.5 ? 0.42 : 0.22;
}
