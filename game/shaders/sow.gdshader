shader_type particles;
// Sows dry grass on the card: every instance owns one square of the ground, and moves to the far side when the eye has left it behind.
#include "common.gdshaderinc"
#include "land.gdshaderinc"
#include "falls.gdshaderinc"
uniform vec3 eye;
uniform int side = 150;
const float CELL = 1.05;

mat4 place(uint index) {
	int n = side;
	ivec2 g = ivec2(int(index) % n, int(index) / n), base = ivec2(floor(eye.xz / CELL)) - n / 2;
	ivec2 c = base + ((g - base) % n + n) % n;
	vec2 id = vec2(c), k = mod(id, 4096.0);
	vec2 w = (id + vec2(hash12(k), hash12(k + 7.7))) * CELL;
	float grown = 0.0;
	vec3 m = ways(w);
	// In patches, thin under the trees, never on a road, on ice or on a steep face
	float patch_ = fbm(w * 0.045 + 13.0) * 0.6 + fbm(w * 0.19) * 0.4;
	float want = smoothstep(0.42, 0.62, patch_) * (1.0 - 0.75 * m.g) * (1.0 - smoothstep(0.08, 0.30, m.r)) * (1.0 - smoothstep(0.25, 0.5, m.b));
	float y = 0.0;
	if (hash12(k + 21.3) < want * 0.85 && abs(road_at(w).g) > 3.4) {
		y = height(w);
		float slope = length(vec2(height(w + vec2(1.0, 0.0)) - y, height(w + vec2(0.0, 1.0)) - y));
		if (y > 0.25 && slope < 0.7 && washed(w, y, 0.3) <= 0.0) grown = 0.75 + 0.65 * hash12(k + 3.1);
	}
	float a = hash12(k + 11.0) * TAU;
	return mat4(vec4(cos(a) * grown, 0.0, sin(a) * grown, 0.0), vec4(0.0, grown, 0.0, 0.0), vec4(-sin(a) * grown, 0.0, cos(a) * grown, 0.0), vec4(w.x, y, w.y, 1.0));
}
void start() {
	TRANSFORM = place(INDEX);
	VELOCITY = vec3(0.0);
}
void process() {
	TRANSFORM = place(INDEX);
	VELOCITY = vec3(0.0);
}
