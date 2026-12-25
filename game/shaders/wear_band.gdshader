shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A woven band: a small pattern of lozenges in two colours.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	vec2 k = abs(fract(m * vec2(38.0, 38.0)) - 0.5);
	float loz = smoothstep(0.02, -0.02, abs(k.x + k.y - 0.42) - 0.07);
	c = mix(c, c * vec3(1.7, 1.5, 1.1), loz * 0.55 * near);
	bump += (vec2(vnoise(m * 700.0)) - 0.5) * 0.35 * near;
}
#include "garment.gdshaderinc"
