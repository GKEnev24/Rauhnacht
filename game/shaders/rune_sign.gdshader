shader_type spatial;
// Frost signs: the light comes and goes along the line of the writing.
#include "common.gdshaderinc"

float sign_(vec2 q, vec3 at, float t) { return 0.70 + 0.55 * smoothstep(0.35, 0.0, abs(fract(at.y * 0.9 - t * 0.22) - 0.5)); }
#include "rune.gdshaderinc"
