shader_type spatial;
// A die cut from bone: corners rubbed round, drilled pips black with old soot, yellow where fingers have been.
#include "common.gdshaderinc"
uniform float half_size = 0.017;
uniform float seed = 0.0;
varying vec3 at;
varying vec3 face;

void vertex() {
	// The box is pulled into a box with round edges
	float r = half_size * 0.30;
	vec3 inner = clamp(VERTEX, vec3(-half_size + r), vec3(half_size - r));
	vec3 out_ = VERTEX - inner;
	face = NORMAL;
	NORMAL = normalize(out_ + NORMAL * 0.0001);
	VERTEX = inner + NORMAL * r;
	at = VERTEX / half_size;
}

float pip(vec2 p, vec2 c) { return smoothstep(0.20, 0.14, length(p - c)); }

// Two and five, one and six, three and four lie opposite each other
float pips(vec2 p, float n) {
	float s = 0.0, k = 0.48;
	if (mod(n, 2.0) > 0.5) s = max(s, pip(p, vec2(0.0)));
	if (n > 1.5) s = max(s, max(pip(p, vec2(-k, k)), pip(p, vec2(k, -k))));
	if (n > 3.5) s = max(s, max(pip(p, vec2(k, k)), pip(p, vec2(-k, -k))));
	if (n > 5.5) s = max(s, max(pip(p, vec2(k, 0.0)), pip(p, vec2(-k, 0.0))));
	return s;
}

void fragment() {
	vec3 f = abs(face);
	float n = f.y > 0.5 ? (face.y > 0.0 ? 1.0 : 6.0) : (f.x > 0.5 ? (face.x > 0.0 ? 2.0 : 5.0) : (face.z > 0.0 ? 3.0 : 4.0));
	vec2 p = f.y > 0.5 ? at.xz : (f.x > 0.5 ? at.zy : at.xy);
	float hole = pips(p, n);
	vec2 q = p * 0.7 + vec2(n * 3.1 + seed, n * 1.7);
	float grain = fbm(vec2(q.x * 3.0, q.y * 14.0));
	float worn = smoothstep(0.75, 1.0, max(abs(p.x), abs(p.y)));
	vec3 c = vec3(0.60, 0.51, 0.36) * (0.74 + 0.42 * grain);
	c = mix(c, vec3(0.34, 0.24, 0.13), smoothstep(0.55, 0.8, vnoise(q * 5.0)) * 0.45);
	c = mix(c, vec3(0.70, 0.62, 0.47), worn * 0.45);
	c = mix(c, vec3(0.10, 0.065, 0.035), smoothstep(0.74, 0.80, vnoise(vec2(q.x * 5.0, q.y * 42.0))) * 0.5);
	ALBEDO = mix(c, vec3(0.018, 0.014, 0.012), hole);
	ROUGHNESS = mix(0.42 + 0.2 * grain, 0.85, hole);
	SPECULAR = 0.45;
	AO = 1.0 - hole * 0.6;
	BACKLIGHT = ALBEDO * 0.10 * (1.0 - hole);
}
