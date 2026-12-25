shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A monk's habit: undyed wool, brown by lamplight, thin at the knees and elbows.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float thin = smoothstep(0.58, 0.72, fbm(m * 3.4 + 8.0));
	c = mix(c, c * 1.35, thin);
	bump += (vec2(vnoise(vec2(m.x * 420.0, m.y * 40.0)), 0.5) - 0.5) * 0.4 * near;
	rough = 0.97;
}
#include "garment.gdshaderinc"
