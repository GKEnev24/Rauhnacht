shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Harness leather: edges burnished black, a line of saddle stitch.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float st = smoothstep(0.30, 0.20, abs(fract(m.x * 170.0) - 0.5)) * smoothstep(0.0016, 0.0008, abs(fract(m.y / 0.03) * 0.03 - 0.004));
	c = mix(c, vec3(0.30, 0.25, 0.17), st * near * 0.8);
	rough *= 0.80;
	shine = 0.55;
}
#include "garment.gdshaderinc"
