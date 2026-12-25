shader_type spatial;
render_mode diffuse_burley;
// Burnt timber: split into square cushions by the fire, grey ash on their tops and a silver sheen inside.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 c = m * vec2(17.0, 11.0) + vec2(vnoise(m * 9.0), vnoise(m * 9.0 + 9.0)) * 1.2, f = abs(fract(c) - 0.5);
	float gap = smoothstep(0.38, 0.49, max(f.x, f.y)), ash = smoothstep(0.55, 0.75, fbm(m * 4.0));
	a = mix(a * (0.6 + 0.9 * hash12(floor(c))), vec3(0.17, 0.165, 0.16), ash * 0.35) * (1.0 - 0.75 * gap);
	n += (fract(c) - 0.5) * 0.9;
	o.g = mix(0.50, 0.95, max(ash, gap));
}
#include "surface.gdshaderinc"
