shader_type spatial;
render_mode diffuse_burley;
// Mossy rock: cushions of dark moss, frozen stiff, with frost on their tips.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float green = smoothstep(0.02, 0.10, a.g - 0.5 * (a.r + a.b) + 0.05), tip = fbm(q * 120.0);
	a *= mix(1.0, 0.55 + 0.9 * tip, green);
	a = mix(a, vec3(0.42, 0.47, 0.47), green * smoothstep(0.60, 0.75, tip) * 0.45);
	o.g = mix(o.g, 1.0, green);
}
#include "surface.gdshaderinc"
