shader_type spatial;
render_mode cull_disabled;
// Augsburg steel: etched bands along the edges, acid-dark in the ground.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float etch = smoothstep(0.50, 0.56, vnoise(vec2(atan(at.x, at.z) * 34.0, at.y * 160.0))) * smoothstep(0.020, 0.014, abs(fract(at.y * 5.0) - 0.5) * 0.2);
	c *= 1.0 - 0.45 * etch * near;
}
#include "plate.gdshaderinc"
