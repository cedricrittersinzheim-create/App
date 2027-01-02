shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_prepass_alpha;

uniform float weather_time = 0.;
uniform vec2 wind_dir = vec2(.86, .51);
uniform float wind_strength = .32;
uniform float cloudiness = .16;
uniform float rain = 0.;

uniform sampler2D road_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_rough : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 wp = world_pos.xz;
	vec2 uv_t = wp * 1.15;
	vec3 alb = texture(road_diff, uv_t).rgb;
	vec3 nor = texture(road_nor, uv_t).rgb;
	float rgh = texture(road_rough, uv_t).r;

	float lane = abs(UV.y - 0.5) * 2.0;
	float edge_n = noise(wp * 5.2) * 0.24 + noise(wp * 14.0) * 0.10;
	float shade = smoothstep(0.30, 0.72, noise(wp * 0.085 - wind_dir * weather_time * 0.032 * wind_strength));

	// Subtle compacted wheel ruts + center crown grass/dust
	float rut = 1.0 - smoothstep(0.04, 0.22, abs(lane - 0.36 + (noise(wp * 2.4) - 0.5) * 0.08));
	float center_tuft = (1.0 - smoothstep(0.0, 0.24, lane)) * smoothstep(0.55, 0.85, noise(wp * 4.5));

	alb *= vec3(0.96, 0.88, 0.76);
	alb = mix(alb, alb * 0.76, rut * (0.42 + 0.22 * rain));
	alb = mix(alb, vec3(0.24, 0.30, 0.14), center_tuft * 0.35);
	alb *= (1.0 - shade * cloudiness * 0.28) * (1.0 - rain * 0.22);

	// Soft irregular alpha feathering into terrain
	float alpha = 1.0 - smoothstep(0.62, 0.98, lane + edge_n - 0.14);

	ALBEDO = alb;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(clamp(rgh * 0.9 + 0.15, 0.58, 0.95), 0.28, clamp(rain * 0.6 + rut * rain * 0.4, 0.0, 1.0));
	SPECULAR = mix(0.24, 0.52, rain);
	ALPHA = alpha;
}
