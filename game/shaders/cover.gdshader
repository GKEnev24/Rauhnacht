shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// What stands in the snow: dead grass, ferns, brush, fallen wood, stones. Bends in the wind and away from whoever walks through.
#include "common.gdshaderinc"
global uniform float wind_strength;
global uniform vec3 hero_pos;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float wither = 0.0;
uniform float bend = 1.0;
uniform float reach = 40.0;
uniform float snow = 0.6;
varying vec3 wpos;
varying float seed;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = hash12(root.xz * 3.7);
	// shrinks into the snow with distance instead of popping
	float d = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	VERTEX *= smoothstep(reach, reach * (0.55 + 0.3 * seed), d);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = max(wpos.y - root.y, 0.0);
	float t = TIME * (1.1 + wind_strength);
	vec3 push = vec3(sin(t * 1.3 + root.x * 0.4 + root.z * 0.3) * 0.5 + 0.6 + sin(t * 4.1 + seed * 30.0) * 0.25, 0.0, cos(t + root.z * 0.5) * 0.3) * wind_strength * 0.35;
	vec2 away = root.xz - hero_pos.xz;
	float l = length(away);
	push.xz += away / max(l, 0.05) * smoothstep(0.75, 0.15, l) * step(abs(root.y - hero_pos.y), 1.5) * 1.6;
	push.y = -length(push.xz) * 0.45;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (push * up * bend);
}

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	ALPHA = a.a * (1.0 + max(textureQueryLod(albedo_tex, UV).x, 0.0) * 0.25);
	// a stalk against the lens dissolves
	if (bend > 0.5) ALPHA *= smoothstep(0.5 + 0.5 * vnoise(UV * 180.0), 1.5, length(VERTEX));
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	float g = dot(a.rgb, vec3(0.35, 0.55, 0.1));
	vec3 c = mix(a.rgb, g * vec3(1.25, 0.98, 0.66), wither) * tint * (0.75 + 0.5 * seed);
	vec3 vn = normalize(NORMAL);
	vec3 up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz;
	float s = snow * smoothstep(0.35, 0.75, up.y * 0.6 + (vnoise(wpos.xz * 9.0 + wpos.y * 7.0) - 0.35));
	ALBEDO = mix(c, vec3(0.78, 0.83, 0.90), s);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.4 * step(0.5, bend);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
}
