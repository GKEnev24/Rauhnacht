// Which ring of distance this version of the thing belongs to (from, to); neighbours cross-fade in a fine grain
uniform vec2 band = vec2(-1.0, 1000000.0);
varying flat vec2 ring;
vec2 ringed(vec3 root, vec3 eye) {
	float d = distance(root.xz, eye.xz);
	return vec2(band.x < 0.0 ? 0.0 : 1.0 - smoothstep(band.x * 0.88, band.x, d), 1.0 - smoothstep(band.y * 0.88, band.y, d));
}
bool outside(vec2 at, vec2 r) {
	float g = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
	return g < r.x || g >= r.y;
}
