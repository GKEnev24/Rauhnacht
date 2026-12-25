shader_type spatial;
// Earth and rock: roots of the trees above come through the roof.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float root = pow(1.0 - abs(fbm(vec2(q.x * 1.3 + q.y * 0.4, q.y * 0.35) + 3.0) * 2.0 - 1.0), 26.0);
	c = mix(c, vec3(0.095, 0.062, 0.038), root * 0.8);
	slope.y += root * 0.4;
}
#include "rock.gdshaderinc"
