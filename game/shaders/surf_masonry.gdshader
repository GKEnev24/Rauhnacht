shader_type spatial;
render_mode diffuse_burley;
// Church masonry: candle smoke has settled on it for three hundred years, thickest higher up.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float soot = smoothstep(0.35, 0.70, fbm(m * vec2(1.2, 0.35) + 5.0)) * smoothstep(0.5, 6.0, w.y - floor(w.y / 40.0) * 40.0);
	a *= mix(vec3(1.0), vec3(0.45, 0.42, 0.40), soot * 0.5);
	n += (vec2(vnoise(m * 95.0), vnoise(m * 95.0 + 31.0)) - 0.5) * 0.45 * near;
}
#include "surface.gdshaderinc"
