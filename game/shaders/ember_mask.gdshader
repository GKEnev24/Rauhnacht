shader_type spatial;
render_mode unshaded, shadows_disabled;
// Eyes behind a mask: the coal is cracked, and dark flakes drift over it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float flake = smoothstep(0.55, 0.75, vnoise(q * 210.0 + vec2(TIME * 0.3, 0.0)));
	c *= 1.0 - 0.6 * flake;
}
#include "ember_eye.gdshaderinc"
