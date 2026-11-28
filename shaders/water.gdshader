shader_type spatial;
// v18 canal water: calm green, depth gradient across the channel, two
// scrolling normal octaves (one texture), cheap fresnel sky reflection.
// Mobile-friendly: 2 texture fetches, no screen/depth textures.
uniform sampler2D noise_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.04, 0.12, 0.13);
uniform vec3 shallow : source_color = vec3(0.17, 0.29, 0.19);
uniform vec3 sky_tint : source_color = vec3(0.55, 0.66, 0.72);
uniform float center_z = 135.0;
uniform float half_width = 12.5;
uniform float use_gradient = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	vec3 n1 = texture(noise_n, p * 0.05 + vec2(TIME * 0.012, TIME * 0.004)).rgb;
	vec3 n2 = texture(noise_n, p * 0.13 - vec2(TIME * 0.006, TIME * 0.015)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.55;
	float across = clamp(abs(wpos.z - center_z) / half_width, 0.0, 1.0);
	float depth_f = mix(1.0, smoothstep(1.0, 0.25, across), use_gradient);
	vec3 base = mix(shallow, deep, depth_f);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(base, sky_tint * 0.35, fres * 0.6);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
