shader_type spatial;
// Coals of the deep: they beat, slowly, all together.
#include "common.gdshaderinc"

float burn(vec2 p, float t) { return (0.55 + 0.45 * sin(t * 0.9)) * (0.7 + 0.6 * vnoise(p * 5.0 - t * 0.1)); }
#include "coals.gdshaderinc"
