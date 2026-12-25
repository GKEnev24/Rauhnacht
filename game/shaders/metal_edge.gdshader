shader_type spatial;
// The ground edge: bright from the stone, with nicks nobody had time to take out.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float nick = smoothstep(0.88, 0.94, vnoise(vec2(at.y * 130.0, 3.0))) * near;
	c = mix(c * 1.06, c * 0.4, nick);
	rough = mix(rough * 0.72, 0.6, nick);
	slope.y += nick * 0.5;
}
#include "blade.gdshaderinc"
