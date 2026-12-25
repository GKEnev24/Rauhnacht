shader_type spatial;
render_mode diffuse_burley;
// A rock face: water has drawn dark bands down it, and they are ice now.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float band_ = smoothstep(0.54, 0.70, fbm(vec2(w.x + w.z, 3.0) * 0.6) * 0.7 + fbm(q * vec2(1.4, 0.2)) * 0.3);
	a *= mix(vec3(1.0), vec3(0.42, 0.47, 0.52), band_);
	o.g = mix(o.g, 0.20, band_ * 0.8);
}
#include "surface.gdshaderinc"
