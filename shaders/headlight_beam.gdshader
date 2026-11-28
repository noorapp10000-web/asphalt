shader_type spatial;
// v25: faint visible headlight beam: brightest at the lens, fading out with
// distance and toward the cone's silhouette.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.82);
uniform float strength = 0.16;
varying float along;

void vertex() {
	along = clamp(0.5 - VERTEX.y / 7.0, 0.0, 1.0); // 0 at the lens, 1 at the far end
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = strength * pow(1.0 - along, 2.2) * smoothstep(0.05, 0.6, facing);
	ALBEDO = tint * a;
	ALPHA = 1.0;
}
