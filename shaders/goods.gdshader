shader_type spatial;
// Shop merchandise: rows of packs / bottles / book spines / folded clothes
// generated from world position so one batched material fills every shelf.
uniform float cell_w = 0.12;      // product width (m)
uniform float cell_h = 0.32;      // shelf band height (m)
uniform float sat = 0.75;
uniform float val = 0.85;
uniform float hue_lo = 0.0;
uniform float hue_hi = 1.0;
uniform float gap = 0.12;         // dark gap between products
uniform float gloss = 0.4;        // 0 matte .. 1 glossy (bottles)
uniform float glow = 0.0;         // fridges / lit displays
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 wpos;
varying vec3 wn;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float u = abs(wn.x) > 0.5 ? wpos.z : wpos.x;
	if (wn.y > 0.5) u = wpos.x + wpos.z;
	float ci = floor(u / cell_w);
	float bi = floor(wpos.y / cell_h);
	float r = h2(vec2(ci, bi));
	float r2 = h2(vec2(bi * 3.1, ci * 0.7 + 4.0));
	// several facings of the same product next to each other
	float grp = floor(ci / (1.0 + floor(r2 * 4.0)));
	float rg = h2(vec2(grp, bi + 9.0));
	vec3 c = hsv(mix(hue_lo, hue_hi, rg), sat * (0.6 + 0.4 * r2), val * (0.65 + 0.35 * rg));
	float fu = fract(u / cell_w);
	float fv = fract(wpos.y / cell_h);
	float top = mix(0.55, 0.95, rg);          // product height inside the band
	float inprod = step(gap * 0.5, fu) * step(fu, 1.0 - gap * 0.5) * step(fv, top);
	// label stripe across the pack
	float lab = step(abs(fv - top * 0.5), top * 0.12);
	c = mix(c, vec3(0.95), lab * 0.55 * step(0.4, r));
	vec3 back = vec3(0.06) * tint;
	vec3 col = mix(back, c * tint, inprod);
	ALBEDO = col;
	ROUGHNESS = mix(0.8, 0.15, gloss * inprod);
	METALLIC = 0.0;
	EMISSION = col * glow * inprod;
}
