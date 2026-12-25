shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A ribbed scarf: deep rows, with ice where he has breathed into it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float rib = 0.5 + 0.5 * sin(m.x * 760.0);
	c *= mix(1.0, 0.60 + 0.5 * rib, near);
	bump.x += cos(m.x * 760.0) * 0.35 * near;
	float rime = smoothstep(0.60, 0.74, fbm(m * 34.0)) * smoothstep(1.35, 1.5, at.y);
	c = mix(c, vec3(0.55, 0.60, 0.66), rime * 0.35);
}
#include "garment.gdshaderinc"
