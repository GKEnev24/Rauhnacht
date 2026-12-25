shader_type spatial;
// Snow lying deep on roofs, walls and graves: wind-packed ripples, blue where the light has gone a long way through it, and crystals that flash.
#include "common.gdshaderinc"
uniform float white = 1.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float dist = length(VERTEX);
	vec3 c = texture(albedo_tex, UV * 0.42).rgb;
	vec3 nm = texture(normal_tex, UV * 0.42).xyz * 2.0 - 1.0;
	float ripple = vnoise(vec2(wpos.x * 2.2 + wpos.z * 0.6, wpos.z * 9.0 - wpos.x * 2.0)) - 0.5;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float lies = clamp(dot(NORMAL, up), 0.0, 1.0);
	NORMAL = normalize(NORMAL + TANGENT * nm.x * 0.5 + BINORMAL * (nm.y * 0.5 + ripple * 0.18));
	// The cut side of a drift is bluer than its top
	ALBEDO = clamp(c * mix(vec3(1.02, 1.20, 1.42), vec3(1.35, 1.40, 1.48), lies), vec3(0.0), vec3(0.93)) * white;
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
	EMISSION = vec3(0.55, 0.65, 0.80) * glints(wpos, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, dist) * lies * 0.6;
	BACKLIGHT = vec3(0.10, 0.15, 0.22);
}
