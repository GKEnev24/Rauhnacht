// The gorge of the Veil, as tools/make_falls.py has cut it: where its water stands, along the fall line t and across it s.
const vec4 gorge = vec4(232.0, -222.0, 0.375343, 0.926887); // Falls.AT and WAY: a point on the fall line, and the way down to the lake
const vec3 waters = vec3(36.6, 0.7, 0.0); // the basin half way down, the pool, the lake

vec2 along(vec2 w) {
	vec2 d = w - gorge.xy;
	return vec2(dot(d, gorge.zw), d.x * gorge.w - d.y * gorge.z);
}
// 1 on what lies under water or is washed by it, 0 on what is dry. y: the hard ground
float washed(vec2 w, float y, float ragged) {
	vec2 q = along(w);
	if (abs(q.y) > 16.0 || q.x < -70.0 || q.x > 56.0) return 0.0;
	if (q.x < -13.0) {
		float side = q.y - 2.4 * sin(q.x * 0.11 + 1.4) * (1.0 - smoothstep(-34.0, -16.0, q.x));
		return (1.0 - smoothstep(1.5, 2.3, abs(side) + ragged)) * smoothstep(-70.0, -62.0, q.x);
	}
	float level = q.x < -1.0 ? waters.x : mix(waters.y, waters.z, smoothstep(20.0, 52.0, q.x));
	return 1.0 - smoothstep(0.03, 0.20, y - level + ragged * 0.35);
}
