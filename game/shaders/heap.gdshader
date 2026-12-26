shader_type spatial;
render_mode depth_draw_always;
// Snow thrown up by somebody underneath: the colour of the ground it came from, and running out into it in crumbs where the two meet.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 w = wpos.xz;
	float clods = vnoise(w * 5.0) * 0.55 + vnoise(w * 17.0 + 3.0) * 0.45;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALPHA = clamp(gap * 9.0 + (clods - 0.6) * 1.5, 0.0, 1.0) * smoothstep(0.0, 0.03, gap);
	float grain = texture(albedo_tex, w * 0.43).r;
	vec3 nm = texture(normal_tex, w * 0.9).xyz * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm.x * 0.8 + (vnoise(w * 9.0) - 0.5) * 0.9, 0.0, nm.y * 0.8 + (vnoise(w * 9.0 + 7.0) - 0.5) * 0.9, 0.0)).xyz);
	ALBEDO = mix(vec3(0.44, 0.48, 0.55), vec3(0.70, 0.72, 0.76), clamp(grain * 0.9 + (clods - 0.5) * 0.9, 0.0, 1.0));
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
