shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D rock_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap, repeat_enable;

varying vec3 local_pos;
varying vec3 world_nrm;

void vertex() {
	vec3 p = VERTEX;
	float chip = sin(p.x * 6.5 + p.z * 5.5) * sin(p.y * 4.5 - p.z * 3.5);
	VERTEX *= 1.0 + chip * 0.14;
	VERTEX.y = min(0.76, VERTEX.y);
	local_pos = VERTEX;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 blend = abs(world_nrm);
	blend /= (blend.x + blend.y + blend.z + 0.0001);
	vec2 uv_x = local_pos.zy * 0.85;
	vec2 uv_y = local_pos.xz * 0.85;
	vec2 uv_z = local_pos.xy * 0.85;
	vec3 alb = texture(rock_diff, uv_x).rgb * blend.x + texture(rock_diff, uv_y).rgb * blend.y + texture(rock_diff, uv_z).rgb * blend.z;
	vec3 nor = texture(rock_nor, uv_x).rgb * blend.x + texture(rock_nor, uv_y).rgb * blend.y + texture(rock_nor, uv_z).rgb * blend.z;
	float rgh = texture(rock_rough, uv_x).r * blend.x + texture(rock_rough, uv_y).r * blend.y + texture(rock_rough, uv_z).r * blend.z;

	// Natural moss & lichen on upward-facing boulder tops
	float moss = smoothstep(0.55, 0.86, world_nrm.y);
	alb = mix(alb * vec3(1.12, 1.10, 1.05), vec3(0.20, 0.27, 0.12), moss * 0.42);

	ALBEDO = alb;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = clamp(rgh * 0.9 + 0.12, 0.65, 0.96);
}
