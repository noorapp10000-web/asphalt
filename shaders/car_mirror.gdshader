shader_type spatial;
// v25: real mirror glass. `view` is the picture of the mirror camera
// (scripts/car.gd _make_mirror); UV is the planar position on the glass.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D view : source_color, filter_linear, hint_default_black;
uniform float live = 0.0;

void fragment() {
	vec3 refl = texture(view, UV).rgb;
	// a real mirror loses a little light and has a faint cool tint
	vec3 glass = refl * vec3(0.90, 0.92, 0.94);
	// soft dark rim on the very edge of the glass
	vec2 e = min(UV, 1.0 - UV);
	float rim = smoothstep(0.0, 0.035, min(e.x, e.y));
	ALBEDO = mix(vec3(0.16, 0.18, 0.2), glass, live) * mix(0.55, 1.0, rim);
}
