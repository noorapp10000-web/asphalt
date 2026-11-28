shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform vec3 leaf : source_color = vec3(0.2, 0.36, 0.12);
varying vec3 wpos;
varying vec3 tid;
float h1(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	tid = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lump = texture(noise_a, w.xz * 0.35 + w.y * 0.2).r;
	VERTEX += NORMAL * (lump - 0.5) * 0.9;
	float sway = sin(TIME * 1.3 + tid.x * 0.3 + tid.z * 0.2) * 0.06 * max(VERTEX.y + 0.5, 0.0);
	VERTEX.x += sway;
	wpos = w;
}
void fragment() {
	float s = h1(floor(tid));
	float n = texture(noise_a, wpos.xz * 1.7 + wpos.y * 1.3).r;
	float n2 = texture(noise_a, wpos.xz * 4.1 - wpos.y * 3.0).r;
	vec3 c = leaf * mix(0.75, 1.3, s) * (0.55 + 0.7 * n) * (0.8 + 0.4 * n2);
	c = mix(c, vec3(0.42, 0.4, 0.15), step(0.85, s) * 0.4);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25, 0.35, 0.1);
	AO = 0.6 + 0.4 * n;
}
