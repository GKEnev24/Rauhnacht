shader_type spatial;
render_mode diffuse_burley;
// Hanging ice: clear, bending what stands behind it, ringed where it froze drop by drop, with white air shut in at its heart.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float rings = vnoise(vec2(wpos.y * 60.0, (wpos.x + wpos.z) * 9.0)) - 0.5;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = normalize(NORMAL + up * rings * 0.45);
	float face = clamp(dot(n, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - face, 3.0);
	float milk = smoothstep(0.55, 1.0, face) * smoothstep(0.42, 0.70, fbm(vec2(wpos.y * 9.0, (wpos.x - wpos.z) * 14.0))) * 0.55;
	vec3 through = textureLod(screen, clamp(SCREEN_UV - n.xy * 0.035, 0.001, 0.999), 0.0).rgb;
	ALBEDO = mix(vec3(0.10, 0.15, 0.19), vec3(0.58, 0.66, 0.74), clamp(milk + edge * 0.5, 0.0, 1.0));
	EMISSION = through * vec3(0.72, 0.86, 0.94) * (1.0 - milk) * (1.0 - edge * 0.8) * 0.8;
	ROUGHNESS = 0.07 + milk * 0.4;
	SPECULAR = 0.65;
	BACKLIGHT = vec3(0.24, 0.34, 0.40);
	NORMAL = n;
}
