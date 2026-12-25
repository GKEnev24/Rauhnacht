shader_type spatial;
// A hearth: small blue tongues where the gas comes out.
#include "common.gdshaderinc"

float burn(vec2 p, float t) { return 0.86 + 0.28 * vnoise(p * 9.0 + vec2(0.0, t * 0.6)); }
#include "coals.gdshaderinc"
