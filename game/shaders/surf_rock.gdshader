shader_type spatial;
render_mode diffuse_burley;
// Broken rock: fresh faces with a glitter of mica, older ones dull and rusty.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float old = smoothstep(0.42, 0.66, fbm(m * 1.4 + 5.0));
	a *= mix(vec3(0.95, 0.98, 1.05), vec3(0.95, 0.80, 0.66), old);
	float mica = step(0.986, hash12(floor(m * 330.0))) * near * (1.0 - old);
	a += mica * 0.18;
	o.g = mix(o.g, 0.18, mica);
	n += (vec2(vnoise(m * 75.0), vnoise(m * 75.0 + 22.0)) - 0.5) * 0.5 * near;
}
#include "surface.gdshaderinc"
