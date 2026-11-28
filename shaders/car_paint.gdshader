shader_type spatial;
// Body-only car paint: recolours only the texels that match the model's
// original body colour (Kenney colormap atlas), keeping glass, lights,
// trim and tyres untouched. Adds clearcoat-like gloss and a dirt/damage mask.

uniform sampler2D tex : source_color, filter_nearest;
uniform vec3 key_col = vec3(1.0);
uniform vec3 paint : source_color = vec3(1.0);
uniform float tol = 0.07;
uniform float metal = 0.45;
uniform float gloss = 0.78;
uniform float damage = 0.0;
uniform float wet = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float d = distance(c, key_col);
	float m = 1.0 - smoothstep(tol, tol * 1.7, d);
	// keep the subtle shading baked into the atlas
	float shade = clamp(dot(c, vec3(0.333)) / max(dot(key_col, vec3(0.333)), 0.05), 0.6, 1.25);
	vec3 body = paint * shade;
	// scratches / dents darken paint as damage grows
	float n = hash(floor(UV * 900.0) + floor(VERTEX.xy * 6.0));
	float scratch = step(1.0 - damage * 0.35, n) * damage;
	body = mix(body, body * 0.35 + vec3(0.12), scratch);
	ALBEDO = mix(c, body, m);
	// glass: dark bluish texels become reflective
	float glass = step(dot(c, vec3(0.333)), 0.32) * step(c.b, c.r + 0.25) * (1.0 - m) * step(abs(c.r - c.g), 0.08);
	METALLIC = metal * m;
	ROUGHNESS = mix(mix(0.7, 0.08, glass), 1.0 - gloss - wet * 0.15, m);
	SPECULAR = mix(0.5, 0.9, max(m, glass));
}
