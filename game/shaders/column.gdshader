shader_type canvas_item;
// Night behind a column of words: thick on the left, and torn like smoke where it ends.
#include "common.gdshaderinc"

void fragment() {
	float edge = UV.x / 0.72 + (fbm(UV * vec2(3.0, 5.0) + vec2(TIME * 0.02, 0.0)) - 0.5) * 0.35 * UV.x;
	COLOR = vec4(0.0, 0.0, 0.0, 0.88 * smoothstep(1.0, 0.0, edge));
}
