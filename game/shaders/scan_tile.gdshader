shader_type spatial;
render_mode diffuse_burley;
// A tiled stove: glazed faces that hold the light of the room, dull clay in the joints.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float joint = smoothstep(0.75, 0.45, o.r);
	o.g = mix(0.22 + 0.18 * fbm(q * 6.0), 0.95, joint);
	a *= mix(1.05, 0.7, joint);
	a *= 1.0 - 0.30 * pow(1.0 - abs(fbm(q * 34.0) * 2.0 - 1.0), 20.0) * near;
}
#include "surface.gdshaderinc"
