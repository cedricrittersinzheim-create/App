shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform float weather_time = 0.;
uniform vec2 wind_dir = vec2(.86, .51);
uniform float wind_strength = .32;
uniform float cloudiness = .16;
uniform float rain = 0.;
uniform float wetness = 0.;

varying vec3 wpos;
varying vec4 tint;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR;
}

float hsh(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hsh(i), hsh(i + vec2(1.0, 0.0)), f.x), mix(hsh(i + vec2(0.0, 1.0)), hsh(i + vec2(1.0, 1.0)), f.x), f.y);
}

float wave_h(vec2 p, float t) {
	vec2 dir1 = wind_dir;
	vec2 dir2 = vec2(-wind_dir.y, wind_dir.x);
	float spd = 0.25 + wind_strength * 0.65;
	float a = n2(p * 2.8 + dir1 * t * 0.45 * spd);
	float b = n2(p * 6.4 - dir2 * t * 0.35 * spd + dir1 * t * 0.22);
	float c = n2(p * 14.0 + (dir1 + dir2) * t * 0.62 * spd);
	return a * 0.50 + b * 0.33 + c * 0.17;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = weather_time;
	float depth = clamp(tint.a, 0.0, 1.0);

	// Analytical normal from dual-layer scrolling wave heightfield
	float eps = 0.045;
	float h0 = wave_h(p, t);
	float hx = wave_h(p + vec2(eps, 0.0), t);
	float hz = wave_h(p + vec2(0.0, eps), t);

	// Rain drop concentric ripples
	vec2 cell = floor(p * 3.2);
	vec2 local = fract(p * 3.2) - vec2(0.3 + 0.4 * hsh(cell), 0.3 + 0.4 * hsh(cell + 17.0));
	float phase = fract(t * 0.95 + hsh(cell + 43.0));
	float r_dist = length(local) - phase * 0.45;
	float ripple = sin(r_dist * 68.0) * exp(-abs(r_dist) * 42.0) * sin(phase * 3.14159) * rain;

	vec3 nrm = normalize(vec3((h0 - hx) * 1.65 + ripple * 0.12, (h0 - hz) * 1.65 + ripple * 0.12, 1.0));
	NORMAL_MAP = nrm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.95;

	// Realistic depth-based absorption (clear sandy-emerald shallows -> deep alpine blue-teal)
	vec3 shallow_col = vec3(0.18, 0.28, 0.22);
	vec3 mid_col = vec3(0.07, 0.17, 0.21);
	vec3 deep_col = vec3(0.028, 0.078, 0.125);
	vec3 water_col = mix(shallow_col, mid_col, smoothstep(0.0, 0.42, depth));
	water_col = mix(water_col, deep_col, smoothstep(0.35, 0.95, depth));

	// Subtle sunlit caustics in shallow water
	float shoal = 1.0 - smoothstep(0.08, 0.55, depth);
	float caust = pow(1.0 - abs(sin(p.x * 5.5 + h0 * 4.2 + t * 0.7) * cos(p.y * 5.5 - h0 * 3.6 + t * 0.5)), 4.0);
	water_col += vec3(0.08, 0.12, 0.09) * caust * shoal * (1.0 - cloudiness * 0.75);

	// Schlick Fresnel sky reflection
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = mix(0.04, 0.88, pow(1.0 - ndotv, 4.0));
	vec3 sky_col = mix(vec3(0.46, 0.62, 0.76), vec3(0.44, 0.48, 0.52), cloudiness);
	vec3 col = mix(water_col, sky_col, fresnel * (0.62 + 0.25 * h0));

	// Gentle shoreline foam & lapping wave crests
	float shore_band = 1.0 - smoothstep(0.01, 0.18, depth);
	float wave_lap = sin(depth * 34.0 - t * 2.2 + h0 * 5.5);
	float foam = clamp(shore_band * (0.45 + 0.55 * smoothstep(0.35, 0.75, h0)) + smoothstep(0.74, 0.98, wave_lap) * (1.0 - smoothstep(0.05, 0.28, depth)) * 0.55, 0.0, 1.0);
	col = mix(col, vec3(0.78, 0.84, 0.83) * (1.0 - cloudiness * 0.22), foam * 0.62);

	ALBEDO = col * (1.0 - cloudiness * 0.15) + vec3(0.04) * abs(ripple);
	ROUGHNESS = mix(0.07, 0.24, clamp(rain * 0.7 + foam * 0.65, 0.0, 1.0));
	METALLIC = 0.04;
	SPECULAR = 0.65;
}
