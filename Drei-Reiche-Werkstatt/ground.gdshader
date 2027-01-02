shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform bool winter = false;
uniform bool build_grid = false;
uniform int realm = 0;
uniform float weather_time = 0.;
uniform vec2 wind_dir = vec2(.86, .51);
uniform float wind_strength = .32;
uniform float cloudiness = .16;
uniform float rain = 0.;
uniform float wetness = 0.;

uniform sampler2D grass_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D dirt_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D rock_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D sand_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D snow_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_rough : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_nrm;
varying float grade;
varying vec4 tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
	grade = 1.0 - abs(world_nrm.y);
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

// Dual-scale anti-tiling texture lookup
vec3 sample_notile(sampler2D tex, vec2 uv, float macro) {
	vec3 a = texture(tex, uv).rgb;
	vec3 b = texture(tex, uv * 0.43 + vec2(0.37, 0.61)).rgb;
	return mix(a, b, macro * 0.55);
}

// Slope-aware rock lookup to avoid stretching on steep cliffs
vec3 sample_cliff(sampler2D tex, vec3 wp, vec3 wn, float scale) {
	vec3 blend = abs(wn);
	blend = max(blend - 0.15, 0.0);
	blend /= (blend.x + blend.y + blend.z + 0.0001);
	vec3 cx = texture(tex, wp.zy * scale).rgb;
	vec3 cy = texture(tex, wp.xz * scale).rgb;
	vec3 cz = texture(tex, wp.xy * scale).rgb;
	return cx * blend.x + cy * blend.y + cz * blend.z;
}

void fragment() {
	vec2 p = world_pos.xz;
	float macro1 = noise(p * 0.18 + vec2(3.1, 7.4));
	float macro2 = noise(p * 0.55 + macro1 * 1.4);
	float detail_n = noise(p * 2.4);
	float fog_factor = smoothstep(0.08, 0.32, tint.g) * tint.a;

	// Cloud shadow drift
	float shade = smoothstep(0.30, 0.72, noise(p * 0.085 - wind_dir * weather_time * 0.032 * wind_strength));

	// Sample PBR texture sets
	vec2 uv_g = p * 0.82;
	vec3 g_alb = sample_notile(grass_diff, uv_g, macro1);
	vec3 g_nor = sample_notile(grass_nor, uv_g, macro1);
	float g_rgh = sample_notile(grass_rough, uv_g, macro1).r;

	vec2 uv_d = p * 0.72;
	vec3 d_alb = sample_notile(dirt_diff, uv_d, macro2);
	vec3 d_nor = sample_notile(dirt_nor, uv_d, macro2);
	float d_rgh = sample_notile(dirt_rough, uv_d, macro2).r;

	vec3 r_alb = sample_cliff(rock_diff, world_pos, world_nrm, 0.58);
	vec3 r_nor = sample_cliff(rock_nor, world_pos, world_nrm, 0.58);
	float r_rgh = sample_cliff(rock_rough, world_pos, world_nrm, 0.58).r;

	vec2 uv_s = p * 0.42;
	vec3 s_alb = sample_notile(sand_diff, uv_s, macro1);
	vec3 s_nor = sample_notile(sand_nor, uv_s, macro1);
	float s_rgh = sample_notile(sand_rough, uv_s, macro1).r;

	// Realm biome color grading on grass
	vec3 realm_tint = realm == 2 ? vec3(1.06, 0.94, 0.66) : (realm == 1 ? vec3(0.74, 0.86, 0.62) : vec3(0.72, 0.94, 0.56));
	vec3 meadow_var = mix(vec3(0.86, 0.94, 0.78), vec3(1.12, 1.03, 0.84), macro1 * 0.65 + macro2 * 0.35);
	g_alb *= realm_tint * meadow_var;
	// Modulate subtly with tile vertex tint (preserves forest floor darkening, unowned dimming, dry patches)
	float grass_mask = smoothstep(0.02, 0.14, tint.g - tint.r + 0.04) * fog_factor;
	float forest_floor = clamp((0.52 - tint.g) * 2.2, 0.0, 0.78) * (0.55 + 0.45 * macro2);

	// Blend meadow grass and forest/earth dirt
	float dirt_w = clamp((1.0 - grass_mask) * 0.42 + forest_floor * 0.52 + smoothstep(0.70, 0.92, macro2) * 0.16, 0.0, 0.85);
	vec3 alb = mix(g_alb, d_alb * vec3(1.06, 0.98, 0.90), dirt_w);
	vec3 nor = mix(g_nor, d_nor, dirt_w);
	float rgh = mix(g_rgh, d_rgh, dirt_w);

	// Riverbank / shoreline wet sand & gravel
	float sand_w = (1.0 - smoothstep(-0.06, 0.065, world_pos.y + 0.03 * (detail_n - 0.5))) * fog_factor;
	float waterline = 1.0 - smoothstep(-0.05, 0.06, world_pos.y);
	vec3 bank_alb = s_alb * mix(vec3(0.96, 0.92, 0.84), vec3(0.55, 0.50, 0.44), waterline * 0.75);
	alb = mix(alb, bank_alb, sand_w * 0.82);
	nor = mix(nor, s_nor, sand_w * 0.82);
	rgh = mix(rgh, mix(s_rgh, 0.35, waterline), sand_w * 0.82);

	// Steep slope & rock cliff + scree transition
	float rock_noise = (macro2 - 0.5) * 0.09 + (detail_n - 0.5) * 0.05;
	float scree_w = smoothstep(0.05, 0.15, grade + rock_noise) * fog_factor;
	float cliff_w = smoothstep(0.11, 0.24, grade + rock_noise) * fog_factor;
	vec3 scree_alb = mix(d_alb, r_alb * 1.15, 0.55);
	alb = mix(alb, scree_alb, scree_w * 0.65);
	alb = mix(alb, r_alb * vec3(0.92, 0.90, 0.88), cliff_w);
	nor = mix(nor, r_nor, max(scree_w * 0.5, cliff_w));
	rgh = mix(rgh, r_rgh, cliff_w);

	// Macro tonal breakup & tile brightness (keeps unowned territory subtly dimmer)
	float lum_hint = clamp(dot(tint.rgb, vec3(0.3, 0.55, 0.15)) * 1.85, 0.62, 1.16);
	alb *= mix(1.0, lum_hint, 0.45);
	alb *= 0.90 + 0.18 * macro1;

	// Cloud shadow + rain wetness & puddles
	float puddle = smoothstep(0.62, 0.80, noise(p * 1.9)) * wetness * wetness * (1.0 - cliff_w);
	alb *= (1.0 - shade * cloudiness * 0.28) * (1.0 - wetness * 0.20) * (1.0 - puddle * 0.14);
	rgh = mix(clamp(rgh * 0.95 + 0.12, 0.48, 0.96), 0.22, clamp(wetness * 0.65 + puddle * 0.78, 0.0, 1.0));

	// Winter snow cover
	if (winter) {
		vec3 sn_alb = sample_notile(snow_diff, p * 0.35, macro1);
		vec3 sn_nor = sample_notile(snow_nor, p * 0.35, macro1);
		float sn_rgh = sample_notile(snow_rough, p * 0.35, macro1).r;
		float cover = smoothstep(0.18, 0.58, 0.45 + 0.35 * macro1 + 0.20 * detail_n - grade * 1.35) * tint.a;
		alb = mix(alb, sn_alb * vec3(0.94, 0.97, 1.02), cover * 0.90);
		nor = mix(nor, sn_nor, cover * 0.85);
		rgh = mix(rgh, clamp(sn_rgh, 0.72, 0.92), cover);
	}

	// Subtle hex build grid when placing buildings
	if (build_grid) {
		float r = p.y / 0.8660254;
		float q = p.x - r * 0.5;
		vec3 axes = vec3(q, r, q + r);
		vec3 lines = abs(fract(axes + 0.5) - 0.5) / max(fwidth(axes), vec3(0.0001));
		float rule = 1.0 - smoothstep(0.35, 1.25, min(lines.x, min(lines.y, lines.z)));
		alb = mix(alb, vec3(0.92, 0.85, 0.62), rule * 0.14 * fog_factor);
	}

	// Fog of war veil on unexplored terrain
	if (tint.a < 1.0) {
		vec2 drift = wind_dir * weather_time * (0.025 + 0.055 * wind_strength);
		float veil = noise(p * 0.25 - drift);
		float clouds = 0.62 * veil + 0.28 * noise(p * 0.61 + drift * 0.64) + 0.10 * macro1;
		vec3 fog = mix(vec3(0.56, 0.60, 0.66), vec3(0.84, 0.87, 0.90), clouds);
		alb = mix(fog, alb, tint.a);
		rgh = mix(0.95, rgh, tint.a);
	}

	ALBEDO = alb;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = mix(1.05, 1.45, cliff_w) * tint.a;
	ROUGHNESS = rgh;
	SPECULAR = mix(0.28, 0.58, clamp(wetness * 0.7 + puddle * 0.8, 0.0, 1.0));
}
