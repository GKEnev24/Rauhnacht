shader_type spatial;
render_mode diffuse_burley;
// Church marble: veins that lie at different depths, and a polish worn off by knees.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float vein = pow(1.0 - abs(fbm(m * 1.7 + fbm(m * 3.0) * 1.5) * 2.0 - 1.0), 12.0);
	a = mix(a, a * vec3(0.50, 0.48, 0.52), vein * 0.6);
	a = mix(a, a * vec3(1.10, 1.02, 0.90), smoothstep(0.4, 0.7, fbm(m * 0.8 + 11.0)));
	o.g *= mix(0.55, 1.0, smoothstep(0.42, 0.62, fbm(m * 1.1 + 4.0)));
}
#include "surface.gdshaderinc"
