shader_type spatial;
// Rolling steel shutter: horizontal ribs, dirt at the bottom, rust and wear.
uniform vec3 col : source_color = vec3(0.55, 0.56, 0.57);
uniform float rust = 0.2;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rib = fract(wpos.y * 9.0);
	float shade = 0.78 + 0.22 * smoothstep(0.0, 0.5, rib) * (1.0 - smoothstep(0.5, 1.0, rib));
	float u = wpos.x + wpos.z;
	float n = texture(noise_a, vec2(u * 0.6, wpos.y * 0.5)).r;
	float nb = texture(noise_b, vec2(u * 0.12, wpos.y * 0.08)).r;
	vec3 c = col * shade * (0.85 + 0.25 * n);
	float rs = smoothstep(0.62 - rust * 0.4, 0.8, nb);
	c = mix(c, vec3(0.42, 0.22, 0.1), rs * rust * 1.6);
	float dirt = 1.0 - smoothstep(0.1, 1.2, wpos.y);
	c *= 1.0 - 0.45 * dirt;
	ALBEDO = c;
	METALLIC = 0.55 * (1.0 - rs);
	ROUGHNESS = 0.5 + 0.4 * rs;
}
