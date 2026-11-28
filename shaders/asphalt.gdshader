shader_type spatial;
// World-space asphalt: aggregate grain, large tonal variation, repair patches,
// hairline cracks, oil stains in lane centres and wet puddles.
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float wet = 0.0;
uniform vec3 tint : source_color = vec3(0.16, 0.16, 0.165);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float grain = texture(noise_a, p * 1.9).r;
	float fine = texture(noise_a, p * 0.31).r;
	float big = texture(noise_b, p * 0.011).r;
	float patch_n = texture(noise_b, p * 0.027 + vec2(0.31, 0.77)).r;
	float patch_m = smoothstep(0.66, 0.69, patch_n);
	vec3 col = tint * (0.78 + 0.44 * fine) * (0.86 + 0.28 * big);
	col = mix(col, tint * 0.62, patch_m * 0.8);
	col += vec3(grain - 0.5) * 0.07;
	// light aggregate speckles
	col += vec3(smoothstep(0.82, 0.9, texture(noise_a, p * 4.7).r)) * 0.08;
	// cracks
	float cr = texture(noise_b, p * 0.09).r;
	float crack = 1.0 - smoothstep(0.0, 0.01, abs(cr - 0.5));
	crack *= smoothstep(0.52, 0.7, texture(noise_b, p * 0.019 + vec2(0.7, 0.2)).r);
	col *= 1.0 - crack * 0.55;
	// oil / tyre darkening blotches
	float oil = smoothstep(0.62, 0.8, texture(noise_b, p * 0.06 + vec2(0.5, 0.1)).r);
	col *= 1.0 - oil * 0.25;
	float puddle = smoothstep(0.6, 0.66, big) * wet;
	float w = clamp(wet, 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.55, w) * (1.0 - puddle * 0.3);
	ROUGHNESS = mix(mix(0.92, 0.82, patch_m), 0.28, w) * (1.0 - puddle * 0.9) + 0.02;
	SPECULAR = 0.35 + w * 0.3;
	NORMAL_MAP = texture(noise_n, p * 0.45).rgb;
	NORMAL_MAP_DEPTH = mix(0.9, 0.25, puddle) * (1.0 - crack * 0.5);
}
