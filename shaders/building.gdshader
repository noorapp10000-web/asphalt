shader_type spatial;
// Procedural facades for unit boxes scaled per building (MultiMesh friendly).
// Ground floor storefronts, window grid with frames, floor cornices, grime,
// glass curtain-wall towers, lit windows at night. All from world position.
uniform float night = 0.0;
uniform float wet = 0.0;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 wn;
varying vec3 bid;
varying float top_y;
varying float base_y;

float h1(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 facade(float s) {
	if (s < 0.16) return vec3(0.78, 0.7, 0.56);   // sandstone
	if (s < 0.30) return vec3(0.86, 0.83, 0.76);  // cream plaster
	if (s < 0.42) return vec3(0.62, 0.42, 0.32);  // terracotta
	if (s < 0.54) return vec3(0.55, 0.55, 0.56);  // concrete
	if (s < 0.64) return vec3(0.72, 0.6, 0.46);   // ochre
	if (s < 0.74) return vec3(0.45, 0.33, 0.27);  // brick
	return vec3(0.82, 0.78, 0.7);                 // off-white
}
vec3 fascia(float s) {
	if (s < 0.2) return vec3(0.65, 0.08, 0.06);
	if (s < 0.4) return vec3(0.06, 0.25, 0.55);
	if (s < 0.6) return vec3(0.08, 0.45, 0.2);
	if (s < 0.8) return vec3(0.12, 0.12, 0.13);
	return vec3(0.85, 0.6, 0.1);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bid = MODEL_MATRIX[3].xyz;
	float hh = length(MODEL_MATRIX[1].xyz) * 0.5;
	top_y = bid.y + hh;
	base_y = bid.y - hh;
}

void fragment() {
	float seed = h1(floor(bid * 0.5) + 0.37);
	float seed2 = h1(floor(bid * 0.5) + 7.1);
	vec3 col;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float n = texture(noise_a, wpos.xz * 0.21 + wpos.y * 0.13).r;
	if (wn.y > 0.5) {
		// roof: bitumen / gravel with darker tiles
		float t = texture(noise_a, wpos.xz * 0.6).r;
		col = vec3(0.32, 0.31, 0.3) * (0.7 + 0.5 * t);
		rough = 0.95;
	} else if (wn.y < -0.5) {
		col = vec3(0.2);
	} else {
		vec2 tg = normalize(vec2(-wn.z, wn.x));
		float u = dot(wpos.xz, tg);
		// boxes lifted off the pavement (upper floors above shop units) keep
		// the window grid of the street but have no storefront band
		bool lifted = base_y > 1.0;
		float y = wpos.y - (lifted ? 0.15 : base_y);
		bool tower = seed > 0.8;
		vec3 wall = facade(seed2) * (0.85 + 0.3 * n);
		// grime: darker near ground and streaks below windows
		float streak = texture(noise_b, vec2(u * 0.35, wpos.y * 0.02)).r;
		wall *= mix(0.78, 1.0, smoothstep(0.0, 6.0, y)) * (0.9 + 0.12 * streak);
		col = wall;
		float gf = 4.4;
		if (y < gf && !lifted) {
			// storefronts: pillars every 6 m, glass, fascia band
			float bay = 6.0;
			float bf = fract(u / bay);
			float bi = floor(u / bay);
			float pillar = step(bf, 0.08) + step(0.92, bf);
			if (y > 3.5) {
				col = fascia(h2(vec2(bi, seed * 31.0))) * (0.9 + 0.2 * n);
				rough = 0.5;
				emit = col * night * 1.4;
			} else if (pillar > 0.5 || y < 0.35) {
				col = wall * 0.8;
			} else {
				bool shutter = h2(vec2(bi, seed * 13.0)) > 0.82;
				if (shutter) {
					float rib = step(0.5, fract(y * 6.0));
					col = vec3(0.45, 0.46, 0.47) * (0.85 + 0.15 * rib);
					metal = 0.6;
					rough = 0.45;
				} else {
					float mull = step(abs(fract(u / bay * 2.0) - 0.5), 0.015);
					col = mix(vec3(0.05, 0.07, 0.08), vec3(0.15), mull);
					rough = 0.06;
					metal = 0.4;
					vec3 shop = mix(vec3(1.0, 0.86, 0.62), vec3(0.85, 0.95, 1.0), h2(vec2(bi, seed)));
					emit = shop * (0.25 + night * 1.8) * (1.0 - mull);
					col += shop * 0.12;
				}
			}
		} else if (tower) {
			float fh = 3.6;
			float fy = fract((y - gf) / fh);
			float mu = fract(u / 1.6);
			float frame = step(mu, 0.04) + step(0.96, mu) + step(fy, 0.07);
			vec3 glass = mix(vec3(0.12, 0.2, 0.26), vec3(0.2, 0.26, 0.3), seed2);
			col = mix(glass * (0.8 + 0.4 * n), vec3(0.6, 0.62, 0.64), clamp(frame, 0.0, 1.0));
			rough = mix(0.05, 0.4, clamp(frame, 0.0, 1.0));
			metal = mix(0.85, 0.5, clamp(frame, 0.0, 1.0));
			float lit = step(0.5, h2(vec2(floor(u / 1.6), floor((y - gf) / fh)) + seed * 91.0));
			emit = vec3(0.9, 0.85, 0.7) * lit * night * 0.9 * (1.0 - clamp(frame, 0.0, 1.0));
		} else {
			float fh = 3.3;
			float ws = mix(2.6, 3.6, seed2);
			float fy = fract((y - gf) / fh);
			float cu = fract(u / ws);
			float ci = floor(u / ws);
			float fl = floor((y - gf) / fh);
			float wwin = mix(0.5, 0.66, seed);
			float x0 = 0.5 - wwin * 0.5;
			float x1 = 0.5 + wwin * 0.5;
			bool inwin = cu > x0 && cu < x1 && fy > 0.22 && fy < 0.84;
			bool frame = cu > x0 - 0.04 && cu < x1 + 0.04 && fy > 0.17 && fy < 0.88;
			float cornice = step(fy, 0.06);
			if (inwin) {
				float shut = h2(vec2(ci, fl) + seed * 17.0);
				if (shut > 0.8) {
					// closed wooden shutters (mashrabiya-ish)
					float slat = step(0.5, fract(fy * 22.0));
					col = mix(vec3(0.36, 0.24, 0.14), vec3(0.28, 0.18, 0.1), slat);
					rough = 0.8;
				} else {
					vec3 g = vec3(0.07, 0.09, 0.11) + vec3(0.1, 0.12, 0.14) * (1.0 - fy);
					col = g;
					rough = 0.08;
					metal = 0.5;
					float lit = step(0.52, h2(vec2(ci, fl) + seed * 53.0));
					vec3 lc = mix(vec3(1.0, 0.78, 0.5), vec3(0.8, 0.88, 1.0), h2(vec2(fl, ci)));
					emit = lc * lit * night * 1.3;
					// curtains
					col = mix(col, lc * 0.25, lit * 0.4 * step(0.6, fract(cu * 3.0 + seed)));
				}
			} else if (frame) {
				col = wall * 0.6;
			} else if (cornice > 0.5) {
				col = wall * 1.1;
			}
			// small balconies on some buildings: darker slab line
			if (seed2 > 0.55 && fy > 0.17 && fy < 0.22 && cu > x0 - 0.1 && cu < x1 + 0.1) {
				col = vec3(0.25);
			}
		}
		// parapet band
		if (wpos.y > top_y - 0.8) { col = wall * 0.75; emit = vec3(0.0); rough = 0.9; metal = 0.0; }
	}
	ALBEDO = col * mix(1.0, 0.8, wet);
	ROUGHNESS = rough * mix(1.0, 0.6, wet);
	METALLIC = metal;
	EMISSION = emit;
}
