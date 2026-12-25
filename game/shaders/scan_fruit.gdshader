shader_type spatial;
render_mode diffuse_burley;
// Fruit and onions from the cellar: a waxy skin, dull where a thumb has been, with brown spots of winter.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float spot_ = smoothstep(0.70, 0.86, vnoise(q * 95.0));
	a = mix(a, a * vec3(0.42, 0.30, 0.20), spot_ * 0.7);
	o.g = mix(0.30 + 0.25 * vnoise(q * 38.0), 0.75, spot_);
}
#include "surface.gdshaderinc"
