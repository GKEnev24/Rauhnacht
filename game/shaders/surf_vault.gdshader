shader_type spatial;
render_mode diffuse_burley;
// A painted vault: blue ground gone to grey, and stars of which only the gold size is left.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 c = m / 0.85, id = floor(c);
	vec2 f = c - id - 0.5 - (vec2(hash12(id), hash12(id + 4.0)) - 0.5) * 0.4;
	float ang = atan(f.y, f.x), star = smoothstep(0.016, 0.0, length(f) - 0.045 - 0.035 * pow(abs(cos(ang * 3.0)), 6.0));
	float left = smoothstep(0.40, 0.60, fbm(m * 1.3 + 7.0));
	a = mix(a * mix(vec3(1.0), vec3(0.72, 0.84, 1.10), left), vec3(0.34, 0.24, 0.09), star * left * 0.7);
	a *= 1.0 - 0.4 * pow(1.0 - abs(fbm(m * 1.8) * 2.0 - 1.0), 30.0);
}
#include "surface.gdshaderinc"
