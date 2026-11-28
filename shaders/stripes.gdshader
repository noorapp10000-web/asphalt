shader_type spatial;
// Painted stripes along world X+Z (Egyptian curbs, speed bumps, bollards).
uniform vec3 col_a : source_color = vec3(0.92, 0.92, 0.88);
uniform vec3 col_b : source_color = vec3(0.07, 0.07, 0.07);
uniform float period = 1.0;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = step(0.5, fract((wpos.x + wpos.z + wpos.y * 0.0001) / period));
	float n = texture(noise_a, wpos.xz * 0.8 + wpos.y).r;
	vec3 col = mix(col_a, col_b, s) * (0.8 + 0.3 * n);
	ALBEDO = col;
	ROUGHNESS = 0.75;
}
