shader_type spatial;
// Holy fire: steady, with motes that rise through it.
#include "common.gdshaderinc"

float sign_(vec2 q, vec3 at, float t) { return 0.85 + 0.8 * smoothstep(0.80, 0.92, vnoise(vec2(q.y * 2.0, at.y * 26.0 - t * 3.0))); }
#include "rune.gdshaderinc"
