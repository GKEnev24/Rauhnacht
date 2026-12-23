shader_type spatial;
render_mode diffuse_burley;
// Ice torn out of the ground: clear and bent at the heart, white with frost at the foot and along the broken edges.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec3 nm = texture(normal_tex, UV * 0.9).xyz * 2.0 - 1.0;
	vec3 n = normalize(NORMAL + TANGENT * nm.x * 0.55 + BINORMAL * nm.y * 0.55);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.5);
	float veins = dot(texture(albedo_tex, UV * 0.8).rgb, vec3(0.6));
	float frost = clamp(smoothstep(-0.05, -0.5, at.y + (fbm(UV * 7.0) - 0.5) * 0.7) + smoothstep(0.55, 0.75, fbm(UV * 11.0)) * 0.6 + edge * 0.5, 0.0, 1.0);
	vec3 through = textureLod(screen, SCREEN_UV - n.xy * 0.07, 2.0).rgb;
	ALBEDO = mix(vec3(0.05, 0.10, 0.14) + veins * vec3(0.5, 0.7, 0.8), vec3(0.50, 0.58, 0.66), frost);
	EMISSION = through * vec3(0.50, 0.68, 0.78) * (1.0 - frost) * (1.0 - edge) * 0.75;
	ROUGHNESS = mix(0.10, 0.70, frost);
	SPECULAR = 0.6;
	BACKLIGHT = vec3(0.20, 0.32, 0.40);
	NORMAL = n;
}
