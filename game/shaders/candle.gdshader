shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The flame of a candle: it leans and ducks in the draught of a cold room, white at the heart and red at the rim.
#include "common.gdshaderinc"
uniform sampler2D flame_tex : source_color, filter_linear_mipmap;
varying float own;

void vertex() {
	own = fract(dot(NODE_POSITION_WORLD, vec3(0.37, 0.11, 0.53)));
	float t = TIME * 1.7 + own * 40.0;
	VERTEX.xz += (vec2(vnoise(vec2(t, 1.0)), vnoise(vec2(t, 7.0))) - 0.5) * 0.004;
}

void fragment() {
	vec4 c = texture(flame_tex, UV);
	float lum = max(c.r, max(c.g, c.b));
	float t = TIME * 6.0 + own * 90.0;
	float duck = 0.80 + 0.20 * vnoise(vec2(t, 3.0)) + 0.12 * vnoise(vec2(t * 3.1, 9.0));
	ALBEDO = c.rgb * mix(vec3(2.6, 1.1, 0.35), vec3(2.7, 2.4, 1.9), smoothstep(0.15, 0.75, lum)) * duck;
}
