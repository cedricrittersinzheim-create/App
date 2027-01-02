shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float weather_time = 0.;
uniform vec2 wind_dir = vec2(.86, .51);
uniform float wind_strength = .32;
uniform float cloudiness = .16;
uniform float rain = 0.;
uniform bool winter = false;
uniform float layer = 0.;
uniform bool use_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;

varying vec4 tint;
varying vec3 leaf;

void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.65 + 0.35 * sin(weather_time * 0.72 + (q.x * wind_dir.x + q.z * wind_dir.y) * 0.21);
	float sway = (sin(weather_time * 1.45 + q.x * 0.52 + q.z * 0.37) * 0.028 + sin(weather_time * 2.8 + q.z * 0.85) * 0.011) * gust;
	vec3 offset = vec3(wind_dir.x, 0.0, wind_dir.y) * sway * wind_strength * (0.06 + clamp(VERTEX.y, 0.0, 2.5) * 0.42) * (0.45 + layer * 0.55);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offset;
	tint = COLOR;
	leaf = VERTEX;
}

void fragment() {
	vec3 col;
	if (use_tex) {
		vec4 tex = texture(albedo_tex, UV);
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		float crown_grad = mix(0.68, 1.12, smoothstep(0.05, 2.2, leaf.y));
		col = tex.rgb * mix(vec3(1.0), tint.rgb * 1.35, 0.42) * (layer > 0.5 ? crown_grad : 0.94);
	} else {
		float detail = sin(leaf.x * 58.0 + sin(leaf.y * 83.0) + leaf.z * 14.0) * sin(leaf.z * 61.0 + leaf.y * 52.0 + sin(leaf.x * 67.0));
		float light = mix(0.58, 0.96, smoothstep(0.18, 2.0, leaf.y));
		col = tint.rgb * (layer > 0.5 ? light : 0.84) * vec3(0.90, 0.86, 0.72) * (1.0 + detail * 0.14);
	}
	col *= (1.0 - rain * 0.14 - cloudiness * 0.09);
	if (winter) {
		float cap = smoothstep(0.14, 0.68, dot(NORMAL, VIEW_MATRIX[1].xyz));
		col = mix(col, vec3(0.68, 0.72, 0.78), cap * 0.82);
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.76, 0.46, rain);
	SPECULAR = 0.28;
	BACKLIGHT = vec3(0.22, 0.28, 0.10) * (1.0 - cloudiness * 0.55);
}
