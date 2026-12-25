shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Boots: creased across the foot, salt-stained, tallow rubbed into the seams.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float fold = pow(1.0 - abs(fbm(m * vec2(9.0, 26.0)) * 2.0 - 1.0), 8.0);
	float salt = smoothstep(0.012, 0.0, abs(at.y - 0.13 - 0.05 * fbm(m * 9.0)));
	c *= 1.0 - 0.45 * fold;
	c = mix(c, vec3(0.26, 0.255, 0.25), salt * 0.45);
	bump += (fbm(m * vec2(9.0, 26.0)) - 0.5) * 0.4;
}
#include "garment.gdshaderinc"
