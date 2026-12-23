shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Hot air over a fire: what lies behind it swims.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 at = o + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 q = UV * vec2(5.0, 6.0) + vec2(0.0, TIME * 1.9);
	vec2 bend = vec2(vnoise(q) - 0.5, vnoise(q * 1.3 + 17.0) - 0.5);
	float in_ = smoothstep(1.0, 0.3, abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = textureLod(screen, SCREEN_UV + bend * in_ * 0.020 / max(-VERTEX.z * 0.18, 0.6), 0.0).rgb;
	ALPHA = in_;
}
