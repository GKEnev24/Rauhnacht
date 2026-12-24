shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The panes of a lantern: smoked by its own flame, and brightest where the eye looks straight through at the fire.
#include "common.gdshaderinc"
uniform float flame_up = 0.10;
varying vec3 at;
varying vec3 fire;

void vertex() {
	at = VERTEX;
	fire = (MODELVIEW_MATRIX * vec4(0.0, flame_up, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(VERTEX);
	float off = length(fire - ray * dot(fire, ray));
	float t = TIME * 5.0;
	float breath = 0.86 + 0.20 * vnoise(vec2(t, 2.0)) + 0.08 * vnoise(vec2(t * 3.3, 8.0));
	float soot = fbm(vec2(at.x + at.z, at.y) * 26.0);
	float near = exp(-off * off * 170.0);
	ALBEDO = vec3(0.22, 0.12, 0.05) * (0.5 + soot);
	EMISSION = (vec3(1.0, 0.42, 0.11) * 0.75 + vec3(1.0, 0.72, 0.36) * near * 2.4) * breath * (0.65 + 0.5 * soot);
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	ALPHA = 0.30 + 0.22 * soot + 0.15 * near;
}
