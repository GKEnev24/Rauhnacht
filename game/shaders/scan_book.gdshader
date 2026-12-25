shader_type spatial;
render_mode diffuse_burley;
// Old books: leather rubbed pale at the edges and greasy from hands, foxed paper.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float paper = smoothstep(0.30, 0.55, min(a.r, min(a.g, a.b)));
	float fox = smoothstep(0.62, 0.85, vnoise(q * 70.0));
	a *= mix(vec3(0.72) + 0.35 * fbm(q * 22.0), mix(vec3(0.92, 0.84, 0.68), vec3(0.62, 0.46, 0.28), fox), paper);
	o.g = mix(0.42 + 0.35 * vnoise(q * 30.0), 0.92, paper);
}
#include "surface.gdshaderinc"
