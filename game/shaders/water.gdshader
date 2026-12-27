shader_type spatial;
render_mode depth_draw_never;
// Running water that has not frozen: clear, bending what lies on its bed, green where it is deep, carried along by its own current.
// COLOR: red and green the current in the world (0.5 is still), blue how white it is beaten there.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D mirror_tex : hint_default_black, filter_linear, repeat_disable; // see mirror.gd
uniform float mirrored = 0.0;
uniform vec2 plunge = vec2(0.0); // where the fall strikes
uniform float force = 0.0;       // and how hard
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float swell(vec2 p) { return vnoise(p * 1.7) * 0.55 + vnoise(p * 4.3 + 9.0) * 0.26 + vnoise(p * 9.7 + 4.0) * 0.07; }
vec2 slope(vec2 p) {
	float a = swell(p);
	return vec2(swell(p + vec2(0.05, 0.0)) - a, swell(p + vec2(0.0, 0.05)) - a) * 20.0;
}
float bed(vec2 uv, vec3 view, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 w = wpos.xz, flow = (COLOR.rg - 0.5) * 4.0;
	// Flow mapping: the pattern is carried off by the current twice, half a turn apart, and each time it is torn too far it fades out
	float t0 = fract(TIME * 0.55 + vnoise(w * 0.4) * 0.6), t1 = fract(t0 + 0.5), k = abs(t0 * 2.0 - 1.0);
	vec2 p0 = w - flow * (t0 - 0.5) * 1.8, p1 = w - flow * (t1 - 0.5) * 1.8 + 13.7;
	float pace = length(flow);
	vec2 s = mix(slope(p0), slope(p1), k) * (0.05 + 0.16 * min(pace, 1.6));
	// Rings run out from where the fall strikes
	vec2 out_ = w - plunge;
	float far = length(out_);
	s += out_ / max(far, 0.1) * sin(far * 5.0 - TIME * 8.0 + vnoise(w * 1.3) * 3.0) * 0.16 * force * exp(-far * 0.22);
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float here = -VERTEX.z;
	float thick = max(bed(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX) - here, 0.0);
	vec2 bent = clamp(SCREEN_UV + (VIEW_MATRIX * vec4(n.x, 0.0, n.z, 0.0)).xy * vec2(0.055, -0.055) * min(thick, 1.0) / max(here * 0.25, 1.0), 0.001, 0.999);
	float deep = bed(bent, VERTEX, INV_PROJECTION_MATRIX) - here;
	if (deep < 0.0) { bent = SCREEN_UV; deep = thick; }
	deep *= length(VERTEX) / max(here, 0.01);
	vec3 clear = exp(-deep * vec3(0.98, 0.54, 0.58));
	vec3 below = textureLod(screen, bent, 0.0).rgb * clear;

	// Foam: where it is beaten, where it runs fast over stones, and a thin line along the shore
	float lace = mix(swell(p0 * 2.6), swell(p1 * 2.6), k), fine = mix(vnoise(p0 * 17.0), vnoise(p1 * 17.0), k);
	float white = COLOR.b * 1.25 + smoothstep(0.16, 0.0, thick) * 0.42 + smoothstep(0.9, 2.0, pace) * 0.25;
	float foam = smoothstep(0.55, 0.85, white * 0.72 + lace * 0.50 + fine * 0.14 - 0.10);
	float brim = smoothstep(0.0, 0.05, thick);

	float graze = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0); // Fresnel: seen from above it is glass, along it a mirror
	vec3 back = vec3(0.0);
	if (mirrored > 0.0) {
		vec2 at = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + vec2(-n.x, n.z) * 0.06;
		back = min(textureLod(mirror_tex, clamp(at, 0.001, 0.999), 0.0).rgb, vec3(6.0));
	}
	ALBEDO = mix(vec3(0.018, 0.052, 0.050) * (1.0 - clear.g), vec3(0.80, 0.85, 0.88), foam);
	EMISSION = (below * (1.0 - graze) + back * graze * mirrored * 0.9) * (1.0 - foam * 0.92);
	ROUGHNESS = mix(0.05, 0.75, foam);
	SPECULAR = mix(mix(0.5, 0.12, mirrored), 0.3, foam);
	ALPHA = brim;
}
