shader_type spatial;
// Shop floors & wall tiles: square tiles with grout, optional checkerboard.
uniform vec3 col_a : source_color = vec3(0.85, 0.84, 0.8);
uniform vec3 col_b : source_color = vec3(0.8, 0.79, 0.75);
uniform vec3 grout : source_color = vec3(0.45, 0.44, 0.42);
uniform float tile = 0.5;
uniform float checker = 0.0;
uniform float gloss = 0.5;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 wn;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = wpos.xz;
	if (abs(wn.x) > 0.5) p = wpos.zy;
	else if (abs(wn.z) > 0.5) p = wpos.xy;
	vec2 g = p / tile;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float ch = mod(id.x + id.y, 2.0);
	float r = h2(id);
	vec3 c = mix(mix(col_a, col_b, r), mix(col_b, col_a, r), checker * ch);
	if (checker > 0.5) c = ch > 0.5 ? col_b : col_a;
	float n = texture(noise_a, p * 0.3).r;
	c *= 0.9 + 0.18 * n;
	float gr = step(f.x, 0.03) + step(f.y, 0.03);
	c = mix(c, grout, clamp(gr, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.25, gloss) + gr * 0.3;
}
