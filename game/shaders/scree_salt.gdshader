shader_type spatial;
// Broken from it: rock salt: banded rose and grey, wet, letting a little light in.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float band_ = vnoise(vec2(at.y * 6.0 + fbm(at.xz * 0.4) * 5.0, 1.0));
	c *= mix(vec3(1.10, 0.86, 0.78), vec3(0.82, 0.86, 0.92), band_);
	float grain = step(0.965, hash12(floor(q * 260.0))) * near;
	rough = mix(rough, 0.08, grain);
	c += grain * 0.10;
	c *= 0.86 + 0.30 * hash12(floor(at.xz * 2.2));
	float dust = smoothstep(0.35, 0.65, fbm(q * 5.0 + 11.0));
	c = mix(c, vec3(dot(c, vec3(0.333))) * 1.15, dust * 0.4);
}
#include "rock.gdshaderinc"
