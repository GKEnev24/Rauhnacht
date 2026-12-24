shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Iron struck from iron: a white-hot head and a tail that is already cooling to red.
#include "card.gdshaderinc"

void vertex() { VERTEX = streak(MODEL_MATRIX, VIEW_MATRIX, VERTEX, 5.0); }

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0), back = UV.y;
	float head = smoothstep(0.30, 0.0, back), line = smoothstep(1.0 - back * 0.7, 0.0, side);
	vec3 hot = mix(COLOR.rgb * vec3(0.8, 0.45, 0.25), COLOR.rgb + vec3(1.2, 1.0, 0.8) * COLOR.a, head);
	ALBEDO = hot;
	ALPHA = COLOR.a * line * (1.0 - back) * smoothstep(0.0, 0.06, back);
}
