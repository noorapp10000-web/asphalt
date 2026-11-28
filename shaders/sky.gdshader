shader_type sky;
// Physically-inspired gradient sky, sun disk + halo, drifting fBm clouds lit
// by the sun, and stars at night.
uniform vec3 top_col : source_color = vec3(0.24, 0.45, 0.85);
uniform vec3 hor_col : source_color = vec3(0.7, 0.8, 0.92);
uniform vec3 ground_col : source_color = vec3(0.3, 0.3, 0.32);
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform float cloud_cover = 0.45;
uniform float night = 0.0;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(hor_col, top_col, pow(clamp(h, 0.0, 1.0), 0.5));
	// horizon haze band
	col = mix(col, hor_col * 1.08, exp(-max(h, 0.0) * 18.0) * 0.6);
	if (h < 0.0) {
		col = mix(hor_col, ground_col, clamp(-h * 5.0, 0.0, 1.0));
	}
	float sd = 0.0;
	vec3 sun_c = vec3(1.0);
	if (LIGHT0_ENABLED) {
		sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
		sun_c = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sun_c * (pow(sd, 8.0) * 0.12 + pow(sd, 90.0) * 0.4);
		col += sun_c * smoothstep(0.99955, 0.9998, sd) * 18.0 * (1.0 - night);
	}
	float cov = 0.0;
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.08) * 0.22;
		vec2 wind = vec2(TIME * 0.0035, TIME * 0.0012);
		float n = texture(cloud_noise, uv + wind).r * 0.58
			+ texture(cloud_noise, uv * 2.3 + wind * 1.9).r * 0.27
			+ texture(cloud_noise, uv * 6.1 + wind * 3.1).r * 0.15;
		float th = 1.0 - cloud_cover;
		cov = smoothstep(th, th + 0.28, n) * smoothstep(0.0, 0.1, h);
		float dens = smoothstep(th, th + 0.55, n);
		vec3 cc = cloud_col * mix(1.05, 0.55, dens);
		cc += sun_c * pow(sd, 6.0) * 0.35 * (1.0 - dens);
		col = mix(col, cc, cov * 0.95);
	}
	if (night > 0.01 && h > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 s = floor(d * 380.0);
		float st = step(0.9975, hash3(s)) * (0.5 + 0.5 * sin(TIME * 2.0 + hash3(s + 1.0) * 40.0));
		col += vec3(st) * night * (1.0 - cov) * smoothstep(0.0, 0.2, h);
	}
	COLOR = col;
}
