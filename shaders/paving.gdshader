shader_type spatial;
// Sidewalk paving tiles (world space), per-tile colour variation and grout.
uniform vec3 col_a : source_color = vec3(0.62, 0.6, 0.56);
uniform vec3 col_b : source_color = vec3(0.55, 0.42, 0.36);
uniform float tile = 0.5;
uniform float pattern = 1.0;
uniform float wet = 0.0;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 wn;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = wpos.xz / tile;
	if (abs(wn.y) < 0.5) { p = vec2(wpos.x + wpos.z, wpos.y) / tile; }
	vec2 c = floor(p);
	vec2 f = fract(p);
	float g = step(0.05, f.x) * step(f.x, 0.95) * step(0.05, f.y) * step(f.y, 0.95);
	float r = h2(c);
	float chk = mod(c.x + c.y, 2.0) * pattern;
	vec3 base = mix(col_a, col_b, chk);
	base *= 0.86 + 0.24 * r;
	float n = texture(noise_a, wpos.xz * 0.35).r;
	base *= 0.85 + 0.3 * n;
	vec3 grout = vec3(0.22, 0.21, 0.2);
	vec3 col = mix(grout, base, g);
	ALBEDO = col * mix(1.0, 0.7, wet);
	ROUGHNESS = mix(0.86, 0.35, wet) + (1.0 - g) * 0.1;
	NORMAL_MAP = normalize(vec3(0.5 + (f.x < 0.06 ? -0.25 : (f.x > 0.94 ? 0.25 : 0.0)), 0.5 + (f.y < 0.06 ? -0.25 : (f.y > 0.94 ? 0.25 : 0.0)), 1.0));
	NORMAL_MAP_DEPTH = 0.6;
}
