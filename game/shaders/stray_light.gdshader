shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// A small cold flame and the haze it lights. It pales when somebody comes near, and dies now and then.
#include "common.gdshaderinc"
uniform float night = 1.0;
uniform vec3 blue : source_color = vec3(0.10, 0.36, 1.0);
varying float seed;
varying float life;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = fract(float(INSTANCE_ID) * 0.618034);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(root, 1.0));
	float d = distance(root, CAMERA_POSITION_WORLD);
	life = smoothstep(5.0, 13.0, d) * smoothstep(70.0, 50.0, d) * smoothstep(0.25, 0.6, vnoise(vec2(TIME * 0.13, seed * 90.0))) * night;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// The flame: narrow, drawn upwards, never still
	vec2 q = p * vec2(1.0, 0.62) + vec2((vnoise(vec2(p.y * 3.0 + TIME * 2.6, seed * 50.0)) - 0.5) * 0.10 * (1.0 - p.y), 0.05);
	float core = exp(-dot(q, q) * 190.0), body = exp(-dot(q, q) * 42.0);
	float haze = exp(-r * r * 5.0) * smoothstep(1.0, 0.6, r);
	float beat = 0.8 + 0.2 * vnoise(vec2(TIME * 5.0, seed * 70.0));
	ALBEDO = (blue * (body * 2.6 + haze * 0.10) + vec3(0.55, 0.80, 1.0) * core * 5.0) * life * beat;
	FOG = vec4(0.0);
}
