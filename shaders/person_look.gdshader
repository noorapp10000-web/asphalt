shader_type spatial;
// v42 "clothes shop": recolours a Rocketbox person per pixel.
// kind 0 = body atlas (skin + clothes), 1 = head atlas (face + painted hair),
// 2 = hair / lash strand cards. Skin is found with a soft YCbCr skin test.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform sampler2D skin_mask : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform bool use_mask = false;
uniform int kind = 0;
uniform bool use_alpha = false;
uniform float alpha_clip = 0.4;
uniform float rough = 0.68;
uniform float spec = 0.35;
uniform bool skin_on = false;
uniform vec3 skin_col = vec3(0.8, 0.6, 0.5);
uniform float skin_ref = 0.45;
uniform bool hair_on = false;
uniform vec3 hair_col = vec3(0.1);
uniform float hair_ref = 0.12;
uniform bool cloth_on = false;
uniform vec3 cloth_col = vec3(0.5);
uniform float cloth_ref = 0.2;

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

float skin_w(vec3 c, float ymin) {
	float y = luma(c);
	float cb = 0.5 - 0.1687 * c.r - 0.3313 * c.g + 0.5 * c.b;
	float cr = 0.5 + 0.5 * c.r - 0.4187 * c.g - 0.0813 * c.b;
	float w = smoothstep(0.29, 0.32, cb) * (1.0 - smoothstep(0.48, 0.51, cb));
	w *= smoothstep(0.515, 0.535, cr) * (1.0 - smoothstep(0.67, 0.69, cr));
	return w * smoothstep(ymin, ymin + 0.04, y);
}

vec3 retint(vec3 c, vec3 target, float ref, float keep) {
	float d = clamp(luma(c) / max(ref, 0.02), 0.0, 2.2);
	vec3 tinted = target * d;
	// keep a little of the original colour variation (lips, freckles, folds)
	vec3 var_c = c / max(luma(c), 0.01) * luma(tinted);
	return clamp(mix(tinted, var_c, keep), 0.0, 1.0);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);   // sRGB values, linearised at the end
	vec3 c = t.rgb;
	vec3 o = c;
	if (kind == 2) {
		if (hair_on) o = retint(c, hair_col, hair_ref, 0.0);
	} else {
		// body: per-model skin mask baked from the atlas (clothes never caught);
		// head: soft colour test (face skin vs painted hair / headscarf)
		float ws = use_mask ? texture(skin_mask, UV).r : skin_w(c, kind == 1 ? 0.17 : 0.12);
		if (skin_on) o = mix(o, retint(c, skin_col, skin_ref, 0.25), ws);
		if (kind == 0 && cloth_on) o = mix(retint(c, cloth_col, cloth_ref, 0.12), o, ws);
		if (kind == 1 && hair_on) {
			float hw = (1.0 - ws) * (1.0 - smoothstep(0.22, 0.4, luma(c)));
			o = mix(o, retint(c, hair_col, max(hair_ref, 0.1), 0.0), hw * 0.9);
		}
	}
	ALBEDO = pow(o, vec3(2.2));
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = spec;
	if (use_normal) NORMAL_MAP = texture(normal_tex, UV).rgb;
	if (use_alpha) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_clip;
	}
}
