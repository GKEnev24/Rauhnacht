shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Whole trees far away: they fade to the blue of the air between.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(0.86, 0.96, 1.12), 0.22);
}
#include "tree.gdshaderinc"
