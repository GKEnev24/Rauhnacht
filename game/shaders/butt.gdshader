shader_type spatial;
// The face of an old target: boards, five painted rings worn by weather, a black eye, and every hole that was ever shot into it.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float radius = 0.46;
uniform float seed = 0.0;
varying vec3 at;
varying vec3 way;

void vertex() { at = VERTEX; way = NORMAL; }

void fragment() {
	float face = smoothstep(0.7, 0.95, abs(way.y));
	vec2 p = at.xz;
	float r = length(p) / radius;
	vec3 wood = texture(albedo_tex, p * 0.75 + 0.5).rgb * vec3(0.95, 0.88, 0.80);
	float weather = fbm(p * 9.0 + seed), flake = fbm(p * 34.0 + seed * 1.7);
	// White, red, white, red, and the black in the middle; two rings of points to each band
	float edge = r * 5.0 + (vnoise(p * 60.0) - 0.5) * 0.05;
	float band = floor(edge);
	vec3 paint = mix(vec3(0.62, 0.58, 0.49), vec3(0.40, 0.075, 0.045), mod(band, 2.0));
	paint = mix(paint, vec3(0.028, 0.026, 0.028), step(edge, 1.0));
	float line_ = smoothstep(0.035, 0.012, abs(fract(edge) - 0.5));
	paint *= 1.0 - 0.45 * line_;
	float coat = smoothstep(0.34, 0.52, flake + 0.30 * (1.0 - weather)) * step(r, 1.0);
	vec3 c = mix(wood, paint, coat * 0.92) * (0.72 + 0.4 * weather);
	// Seams between the boards, and holes that somebody has pulled a bolt out of
	float seam = smoothstep(0.004, 0.0015, abs(mod(p.x, 0.15) - 0.075));
	c *= 1.0 - 0.8 * seam;
	float hole = 0.0;
	for (int i = 0; i < 14; i++) {
		vec2 h = vec2(hash12(vec2(float(i), seed)), hash12(vec2(float(i) + 40.0, seed)));
		vec2 o = vec2(cos(h.x * 6.283), sin(h.x * 6.283)) * h.y * radius * 0.85;
		hole = max(hole, smoothstep(0.0085, 0.005, length(p - o)));
	}
	c *= 1.0 - 0.9 * hole;
	vec3 straw = vec3(0.40, 0.31, 0.16) * (0.6 + 0.6 * vnoise(vec2(atan(p.x, p.y) * 90.0, at.y * 60.0)));
	ALBEDO = mix(straw, c, face);
	NORMAL_MAP = texture(normal_tex, p * 0.75 + 0.5).rgb;
	NORMAL_MAP_DEPTH = 0.8 * face;
	ROUGHNESS = mix(0.95, 0.72, coat * face);
	SPECULAR = 0.3;
}
