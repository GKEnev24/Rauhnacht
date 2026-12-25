shader_type spatial;
// Mine rock: tool marks of nine generations, green copper weeping from the seams.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float pick = smoothstep(0.80, 0.88, vnoise(vec2(q.x * 7.0 + q.y * 6.0, (q.y - q.x) * 34.0)));
	c *= 1.0 + 0.45 * pick * near;
	c = mix(c, vec3(0.050, 0.125, 0.100), smoothstep(0.68, 0.80, fbm(vec2(q.x * 1.6, q.y * 0.35) + 6.0)) * 0.16);
}
#include "rock.gdshaderinc"
