shader_type spatial;
render_mode unshaded, shadows_disabled;
// A horsehair line: it is only seen where the light runs along it.
#include "common.gdshaderinc"
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = vec3(0.16, 0.17, 0.19) * (0.5 + 0.9 * vnoise(at.xy * 40.0 + at.z * 30.0));
	ALPHA = 0.75;
}
