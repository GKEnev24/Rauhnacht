shader_type spatial;
render_mode diffuse_burley;
// A strongbox: straps of iron over oak, bitten by rust round every nail.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float bite = smoothstep(0.54, 0.70, fbm(q * 23.0)) * step(0.4, o.b);
	a = mix(a, vec3(0.13, 0.055, 0.022), bite * 0.75);
	o.b *= 1.0 - bite;
	o.g = mix(o.g * 0.9, 0.95, bite);
}
#include "surface.gdshaderinc"
