shader_type spatial;
render_mode blend_mix, depth_draw_never;
// A hole cut through the lake: black water that moves, a wall of blue ice, slush and chips round the rim.
#include "common.gdshaderinc"
varying vec3 at;
varying vec3 world;
void vertex() { at = VERTEX; world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz / 0.62;
	float r = length(p) + 0.05 * (vnoise(p * 5.0 + world.xz) - 0.5) + 0.02 * vnoise(p * 21.0);
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	// The water lies a hand below the ice: look at it there
	vec2 deep = p - eye.xz / max(eye.y, 0.25) * 0.16;
	float inside = length(deep) + 0.05 * (vnoise(p * 5.0 + world.xz) - 0.5);
	float hole = smoothstep(0.56, 0.54, r), water = smoothstep(0.55, 0.52, inside) * hole;
	float t = TIME * 0.6;
	vec2 w = deep * 9.0;
	float a = vnoise(w + t) + vnoise(w * 1.9 - t * 1.3), b = vnoise(w + t + vec2(0.35, 0.0)) + vnoise(w * 1.9 - t * 1.3 + vec2(0.35, 0.0)), d = vnoise(w + t + vec2(0.0, 0.35)) + vnoise(w * 1.9 - t * 1.3 + vec2(0.0, 0.35));
	vec3 wall = mix(vec3(0.10, 0.22, 0.27), vec3(0.42, 0.55, 0.60), vnoise(vec2(atan(p.y, p.x) * 9.0, inside * 14.0)));
	vec3 c = mix(wall, vec3(0.004, 0.009, 0.012), water);
	float chips = fbm(p * 13.0 + world.xz), slush = smoothstep(0.54, 0.58, r) * smoothstep(1.0, 0.62, r + 0.35 * (chips - 0.5));
	c = mix(c, vec3(0.60, 0.67, 0.73) * (0.65 + 0.6 * chips), 1.0 - hole);
	ALBEDO = c;
	ALPHA = clamp(hole + slush * 0.95, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.8, 0.25, hole), 0.03, water);
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(a - b, 0.0, a - d) * 0.35 * water + vec3(chips - 0.5, 0.0, 0.5 - chips) * 0.8 * (1.0 - hole), 0.0)).xyz);
}
