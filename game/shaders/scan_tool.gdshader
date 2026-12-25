shader_type spatial;
render_mode diffuse_burley;
// A miner's tool: ash handle black from hands, iron ground bright at the point.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float grip = smoothstep(0.40, 0.65, fbm(q * vec2(3.0, 9.0)));
	a *= mix(1.0, 0.55, grip * (1.0 - o.b));
	o.g *= mix(1.0, 0.65, grip);
}
#include "surface.gdshaderinc"
