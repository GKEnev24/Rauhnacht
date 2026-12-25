shader_type spatial;
render_mode diffuse_burley;
// Field stones in lime mortar: lichen in round patches, and grit that catches the light.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float lichen = smoothstep(0.66, 0.74, fbm(m * 5.0 + 3.0)) * smoothstep(0.45, 0.6, fbm(m * 0.7));
	a = mix(a, vec3(0.30, 0.31, 0.22) * (0.7 + 0.6 * vnoise(m * 60.0)), lichen * 0.55);
	n += (vec2(vnoise(m * 170.0), vnoise(m * 170.0 + 40.0)) - 0.5) * 0.30 * near;
}
#include "surface.gdshaderinc"
