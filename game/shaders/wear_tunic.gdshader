shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A quilted tunic: greasy at the collar and sleeves, seams drawn tight.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float grease = smoothstep(0.50, 0.70, fbm(m * 7.0 + 2.0));
	c *= mix(1.0, 0.62, grease);
	rough = mix(rough, 0.62, grease);
	bump += (vec2(vnoise(m * 240.0), vnoise(m * 240.0 + 9.0)) - 0.5) * 0.30 * near;
}
#include "garment.gdshaderinc"
