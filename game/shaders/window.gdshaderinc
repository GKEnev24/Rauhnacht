// A lit window at night: old uneven panes, frost creeping in from the leads, firelight that breathes, and now and then someone passing.
// With CLEAR it can be looked through: then "clear" turns the painted glow into plain glass.
#include "common.gdshaderinc"
varying vec3 wpos;
varying vec3 wn;
// How much light there is behind the windows at this hour: 1 in the evening
global uniform float hearths;
#ifdef CLEAR
instance uniform float clear = 0.0;
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), wn) + vec3(0.0001, 0.0, 0.0));
	vec2 p = vec2(dot(wpos, side), wpos.y);
	float room = hash12(floor(vec2(dot(wpos, side), dot(wpos, wn)) / 3.0) + floor(wpos.y / 3.0) * 7.0);
	// Panes of 14 by 18 centimetres, each set a little askew
	vec2 cell = p / vec2(0.14, 0.18), id = floor(cell), f = fract(cell);
	float askew = hash12(id + 3.0);
	vec2 bend = vec2(vnoise(p * 21.0 + askew * 9.0), vnoise(p * 19.0 + 5.0)) - 0.5;
	float edge = min(min(f.x, 1.0 - f.x) * 0.14, min(f.y, 1.0 - f.y) * 0.18);
	float frost = smoothstep(0.050, 0.008, edge + (fbm(p * 34.0) - 0.45) * 0.075);
#ifdef CLEAR
	frost = mix(frost, ferns(p), clear); // whoever stands close enough to look in sees no small panes, only what has grown on the glass
#endif
	float fire = 0.82 + 0.12 * vnoise(vec2(TIME * 3.1, room * 50.0)) + 0.10 * vnoise(vec2(TIME * 9.0, room * 90.0));
	float glow = 0.62 + 0.55 * vnoise(p * 1.3 + bend * 0.8 + room * 20.0);
	// Someone crosses the room about twice a minute
	float walk = (fract(TIME / (24.0 + room * 20.0) + room) * 14.0 - 2.0) * (room > 0.5 ? 1.0 : -1.0);
	float who = smoothstep(0.34, 0.16, abs(mod(p.x + bend.x * 0.08, 8.0) - 4.0 - walk));
	float deep = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 0.5);
	vec3 warm = mix(vec3(1.0, 0.36, 0.09), vec3(1.0, 0.62, 0.26), clamp(glow * fire, 0.0, 1.0));
	EMISSION = warm * glow * fire * (1.0 - 0.62 * who) * mix(0.75, 1.15, askew) * mix(2.5, 1.35, frost) * mix(0.6, 1.0, deep) * hearths;
	ALBEDO = mix(vec3(0.05, 0.03, 0.02), vec3(0.42, 0.44, 0.48), frost);
	ROUGHNESS = mix(0.12, 0.85, frost);
	NORMAL = normalize(NORMAL + vec3(bend * 0.25, 0.0));
#ifdef CLEAR
	float glance = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	EMISSION *= 1.0 - clear;
	SPECULAR = mix(0.5, 0.10, clear);
	ALPHA = mix(1.0, clamp(0.03 + frost * 0.22 + glance * 0.35, 0.0, 1.0), clear);
#endif
}
