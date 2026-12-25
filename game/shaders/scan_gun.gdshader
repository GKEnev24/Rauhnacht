shader_type spatial;
render_mode diffuse_burley;
// A bronze gun: green in the engraving, dull brown on the barrel, black at the mouth.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float green = smoothstep(0.56, 0.72, fbm(q * 7.0 + 3.0));
	a = mix(a, vec3(0.060, 0.115, 0.090), green * 0.35);
	o.g = mix(o.g * 0.85, 0.8, green);
}
#include "surface.gdshaderinc"
