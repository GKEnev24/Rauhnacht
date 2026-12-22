shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// One licking flame on an upright card.
#include "common.gdshaderinc"
uniform vec3 hot : source_color = vec3(1.0, 0.62, 0.22);
uniform vec3 cool : source_color = vec3(1.0, 0.16, 0.02);
uniform float power = 4.0;
varying float seed;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(o.x * 0.73 + o.z * 0.37 + o.y) * 40.0;
	vec3 to = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0));
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * s, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(to * s, 0.0), vec4(o, 1.0));
}
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 1.7 + seed;
	float n = fbm(vec2(u.x * 1.7 + seed, u.y * 2.1 - t * 1.6)), m = fbm(vec2(u.x * 4.1, u.y * 4.3 - t * 2.7 + seed));
	u.x += (n - 0.5) * 0.95 * u.y;
	float w = (1.0 - pow(u.y, 0.8)) * 0.62 * smoothstep(0.0, 0.12, u.y);
	float d = smoothstep(w, w * 0.25, abs(u.x)) * smoothstep(1.0, 0.45, u.y + (m - 0.5) * 0.75);
	d *= 0.55 + 0.75 * m;
	ALBEDO = mix(cool, hot, clamp(d * 1.5 - u.y * 0.45, 0.0, 1.0)) * d * power;
}
