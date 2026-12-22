shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// The edge of a fight: low ground mist, torn by the wind.
#include "common.gdshaderinc"
uniform vec4 tint;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// round the ring in metres, so nothing is stretched
	vec2 u = vec2((wpos.x + wpos.z) * 0.32 + (wpos.x - wpos.z) * 0.21, wpos.y * 0.55 - TIME * 0.12);
	vec2 bend = vec2(fbm(u * 0.7 + TIME * 0.05), fbm(u * 0.7 + 19.0 - TIME * 0.04)) * 2.2;
	float k = fbm(u + bend);
	float high = 1.0 - UV.y;
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float soft = clamp((VERTEX.z - back.z / back.w) * 0.7, 0.0, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp(tint.a * 2.4 * smoothstep(0.32, 0.75, k) * pow(1.0 - high, 1.6) * soft * smoothstep(1.0, 4.0, -VERTEX.z), 0.0, 0.6);
}
