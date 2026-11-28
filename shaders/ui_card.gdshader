shader_type canvas_item;
// v34 (ع الأسفلت) menu card: cover-fit photo, rounded corners, bottom fade
// for the title, gold border that glows on hover, slow zoom on hover.

uniform sampler2D photo : source_color, filter_linear_mipmap;
uniform vec2 rect_size = vec2(200.0, 300.0);
uniform vec2 tex_size = vec2(600.0, 800.0);
uniform float radius = 18.0;
uniform float hover = 0.0;
uniform float fade_from = 0.42;
uniform vec4 accent : source_color = vec4(0.98, 0.72, 0.22, 1.0);

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 rs = rect_size;
	float sc = max(rs.x / tex_size.x, rs.y / tex_size.y) * (1.0 + 0.06 * hover);
	vec2 px = UV * rs - rs * 0.5;
	vec2 tuv = (px / sc + tex_size * 0.5) / tex_size;
	vec4 c = texture(photo, tuv);
	float g = smoothstep(fade_from, 1.0, UV.y);
	c.rgb = mix(c.rgb, vec3(0.012, 0.014, 0.03), g * 0.92);
	c.rgb *= 0.88 + 0.18 * hover;
	float d = rbox(px, rs * 0.5, radius);
	float a = 1.0 - smoothstep(-1.0, 0.5, d);
	float bw = 2.0 + 2.0 * hover;
	float border = smoothstep(-bw - 1.0, -bw, d) * a;
	c.rgb = mix(c.rgb, accent.rgb, border * (0.55 + 0.45 * hover));
	COLOR = vec4(c.rgb, a);
}
