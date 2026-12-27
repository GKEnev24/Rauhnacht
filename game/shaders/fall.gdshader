shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap;
// Falling water. UV: metres across, and seconds since it left the edge, so that whatever is drawn on it falls as it does, faster and
// drawn out longer the further down. UV2: across and down as parts of the whole.
#include "common.gdshaderinc"
uniform float seed = 0.0;
uniform float dense = 0.5;

float strand(vec2 p) {
	// Each strand is pulled a little to one side and back: the current across the fall
	p.x += (vnoise(p * vec2(0.9, 1.6) + seed) - 0.5) * 0.55;
	return vnoise(p * vec2(2.1, 1.5) + seed) * 0.40 + vnoise(p * vec2(6.5, 2.6) + seed * 3.0) * 0.34 + vnoise(p * vec2(19.0, 5.5) + seed * 7.0) * 0.26;
}

void fragment() {
	vec2 p = vec2(UV.x, UV.y - TIME);
	float a = strand(p), b = strand(p + vec2(0.035, 0.0));
	float torn = mix(0.10, 0.42, smoothstep(0.02, 0.85, UV2.y));       // the further it falls, the more it comes apart
	float side = smoothstep(0.0, 0.22, UV2.x) * smoothstep(1.0, 0.78, UV2.x);
	float body = smoothstep(torn, torn + 0.30, a * 0.95 + side * 0.34 - 0.40 + dense * 0.32);
	float beads = smoothstep(0.62, 0.78, vnoise(p * vec2(34.0, 16.0))) * smoothstep(0.3, 0.9, UV2.y) * side * 0.5;
	ALPHA = clamp(body * mix(0.72, 0.50, UV2.y) + beads * 0.5, 0.0, 0.92) * smoothstep(1.0, 0.95, UV2.y) * smoothstep(0.0, 0.03, UV2.y) * smoothstep(0.35, 1.6, length(VERTEX));
	float lit = smoothstep(0.35, 0.75, a);
	ALBEDO = mix(vec3(0.24, 0.34, 0.38), vec3(0.80, 0.85, 0.88), max(lit, UV2.y * 0.45));
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (VIEW_MATRIX * vec4(0.0, 0.35, 0.0, 0.0)).xyz + TANGENT * (a - b) * 5.0);
	BACKLIGHT = vec3(0.42, 0.50, 0.54);
	ROUGHNESS = 0.35;
	SPECULAR = 0.35;
}
