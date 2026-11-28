shader_type spatial;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_n : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_a, p * 0.9).r;
	float b = texture(noise_b, p * 0.02).r;
	float d = smoothstep(0.55, 0.75, texture(noise_b, p * 0.05 + 0.4).r);
	vec3 lush = vec3(0.16, 0.3, 0.09);
	vec3 dry = vec3(0.38, 0.36, 0.2);
	vec3 col = mix(lush, lush * 1.35, b) * (0.75 + 0.5 * a);
	col = mix(col, dry, d * 0.55);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	NORMAL_MAP = texture(noise_n, p * 1.3).rgb;
	NORMAL_MAP_DEPTH = 1.2;
}
