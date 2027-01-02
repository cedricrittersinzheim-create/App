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
	vec2 uv_t = wp * 1.45;
	vec3 alb = texture(road_diff, uv_t).rgb;
	vec3 nor = texture(road_nor, uv_t).rgb;
	float rgh = texture(road_rough, uv_t).r;

	float lane = abs(UV.y - 0.5) * 2.0;
	float edge_n = noise(wp * 6.5) * 0.20 + noise(wp * 16.0) * 0.08;
	float shade = smoothstep(0.30, 0.72, noise(wp * 0.085 - wind_dir * weather_time * 0.032 * wind_strength));

	// Warm worn cobblestone with mossy/earthy edges instead of cartoon pebble curbs
	float edge_dirt = smoothstep(0.60, 0.90, lane + edge_n * 0.5);
	alb *= vec3(0.74, 0.70, 0.63);
	alb = mix(alb, vec3(0.28, 0.24, 0.17), edge_dirt * 0.52);
	alb *= (1.0 - shade * cloudiness * 0.28) * (1.0 - rain * 0.22);

	float alpha = 1.0 - smoothstep(0.68, 0.99, lane + edge_n - 0.12);

	ALBEDO = alb;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = mix(clamp(rgh * 0.85 + 0.12, 0.52, 0.92), 0.24, rain * 0.75);
	SPECULAR = mix(0.32, 0.62, rain);
	ALPHA = alpha;
}
