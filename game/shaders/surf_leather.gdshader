shader_type spatial;
render_mode diffuse_burley;
// Tanned leather: a pebbled grain, creased where it bends, shiny where it rubs.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float rub = smoothstep(0.50, 0.70, fbm(m * 5.0 + 2.0)), fold = pow(1.0 - abs(fbm(m * 13.0) * 2.0 - 1.0), 10.0);
	a *= mix(0.82, 1.25, rub) * (1.0 - 0.45 * fold);
	n += (vec2(vnoise(m * 420.0), vnoise(m * 420.0 + 60.0)) - 0.5) * 0.35 * near;
	o.g *= mix(1.0, 0.62, rub);
}
#include "surface.gdshaderinc"
