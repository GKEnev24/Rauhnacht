shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Gloves: soft leather wrinkled over the knuckles, dark in the palm.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float wr = pow(1.0 - abs(fbm(m * 48.0) * 2.0 - 1.0), 7.0);
	c *= 1.0 - 0.40 * wr * near;
	bump += (vec2(fbm(m * 48.0), fbm(m * 48.0 + 6.0)) - 0.5) * 0.45 * near;
	rough *= 0.92;
}
#include "garment.gdshaderinc"
