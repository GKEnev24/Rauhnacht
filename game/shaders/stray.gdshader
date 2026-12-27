shader_type particles;
// Will-o'-the-wisps: here and there over bog, ice and forest floor one drifts at the height of a man's knee.
#include "common.gdshaderinc"
#include "land.gdshaderinc"
uniform vec3 eye;
const float CELL = 11.0;

mat4 place(uint index, float time) {
	ivec2 g = ivec2(int(index) % 13, int(index) / 13), base = ivec2(floor(eye.xz / CELL)) - 6;
	ivec2 c = base + ((g - base) % 13 + 13) % 13;
	vec2 id = vec2(c), k = mod(id, 1024.0);
	float r = hash12(k + 2.0);
	vec2 w = (id + 0.5) * CELL + vec2(sin(time * 0.11 + r * 40.0) + 0.5 * sin(time * 0.31 + r * 9.0), cos(time * 0.09 + r * 70.0) + 0.5 * cos(time * 0.27)) * 2.6;
	vec3 m = ways(w);
	float want = max(smoothstep(0.3, 0.7, m.b) * 0.30, m.g * 0.16) * step(5.0, road_at(w).g);
	float on = step(hash12(k + 31.0), want) * (0.55 + 0.45 * r);
	float y = max(height(w), 0.05) + 0.7 + 0.35 * sin(time * 0.5 + r * 20.0);
	return mat4(vec4(on, 0.0, 0.0, 0.0), vec4(0.0, on, 0.0, 0.0), vec4(0.0, 0.0, on, 0.0), vec4(w.x, y, w.y, 1.0));
}
void start() {
	TRANSFORM = place(INDEX, TIME);
	VELOCITY = vec3(0.0);
}
void process() {
	TRANSFORM = place(INDEX, TIME);
	VELOCITY = vec3(0.0);
}
