shader_type spatial;
// One material for every kit building (landmarks, street kit).
// Everything travels per vertex so a whole building is ONE draw call:
//   COLOR.rgb = albedo (linear), UV.x = roughness, UV.y = metallic,
//   UV2.x = emission strength, UV2.y = blink phase (0 = steady).
uniform float night = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
	SPECULAR = 0.5;
	float e = UV2.x;
	if (e > 0.0) {
		float k = 0.6 + night * 2.4;
		if (UV2.y > 0.0) {
			k *= step(0.5, fract(TIME * 1.6 + UV2.y));
		}
		EMISSION = COLOR.rgb * e * k;
	}
}
