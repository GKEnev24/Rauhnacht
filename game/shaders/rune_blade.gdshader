shader_type spatial;
// Fire on an edge: it runs out to the point and drips off.
#include "common.gdshaderinc"

float sign_(vec2 q, vec3 at, float t) { return 0.55 + 0.9 * pow(vnoise(vec2(at.y * 7.0 - t * 2.4, 5.0)), 2.0); }
#include "rune.gdshaderinc"
