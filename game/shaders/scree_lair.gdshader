shader_type spatial;
// Broken from it: glacier: air bubbles in strings, and cracks as white as chalk.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float crack = pow(1.0 - abs(fbm(q * 0.8 + 9.0) * 2.0 - 1.0), 44.0);
	c = mix(c, vec3(0.50, 0.58, 0.64), crack * 0.55);
	float bubble = smoothstep(0.30, 0.18, length(fract(q * 26.0) - 0.5)) * step(0.93, hash12(floor(q * 26.0))) * near;
	c += bubble * 0.07;
	c *= 0.86 + 0.30 * hash12(floor(at.xz * 2.2));
	float dust = smoothstep(0.35, 0.65, fbm(q * 5.0 + 11.0));
	c = mix(c, vec3(dot(c, vec3(0.333))) * 1.15, dust * 0.4);
}
#include "rock.gdshaderinc"
