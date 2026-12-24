shader_type spatial;
// Hammered silver and copper, struck off centre and worn flat by a hundred years of thumbs.
#include "common.gdshaderinc"
uniform float seed = 0.0;
varying vec3 at;
varying vec3 way;

void vertex() { at = VERTEX / 0.0125; way = NORMAL; }

float relief(vec2 p) {
	p += (vec2(hash12(vec2(seed, 1.0)), hash12(vec2(seed, 2.0))) - 0.5) * 0.16;
	float r = length(p), a = atan(p.y, p.x);
	float h = smoothstep(0.07, 0.03, abs(r - 0.80)) * step(0.0, sin(a * 34.0));
	h = max(h, smoothstep(0.05, 0.02, abs(r - 0.64)));
	// Round the rim an inscription nobody can read any more, in the middle a cross
	h = max(h, smoothstep(0.06, 0.03, abs(r - 0.72)) * step(0.45, vnoise(vec2(a * 9.0 + seed, 3.0))));
	float cross_ = min(abs(p.x), abs(p.y));
	h = max(h, smoothstep(0.11, 0.06, cross_) * step(r, 0.52));
	h = max(h, smoothstep(0.10, 0.06, abs(length(abs(p) - vec2(0.28)) - 0.09)) * step(r, 0.56));
	return h;
}

void fragment() {
	float flat_ = smoothstep(0.6, 0.9, abs(way.y));
	vec2 p = at.xz;
	float e = 0.03, h = relief(p);
	vec2 d = vec2(relief(p + vec2(e, 0.0)) - h, relief(p + vec2(0.0, e)) - h) * flat_;
	float wear = fbm(p * 2.6 + seed);
	float copper = step(0.62, hash12(vec2(seed, 7.0)));
	vec3 c = mix(vec3(0.62, 0.60, 0.55), vec3(0.52, 0.27, 0.14), copper);
	c *= 0.55 + 0.55 * mix(1.0, h, 0.5 * flat_) * (0.7 + 0.6 * wear);
	ALBEDO = mix(c, c * vec3(0.20, 0.17, 0.14), smoothstep(0.62, 0.35, wear) * (1.0 - h * flat_) * 0.8);
	METALLIC = 0.92;
	ROUGHNESS = 0.34 + 0.3 * (1.0 - wear);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-d.x, 0.0, -d.y, 0.0)).xyz * 0.55);
}
