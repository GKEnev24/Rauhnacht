shader_type canvas_item;
// The rim of sight: always a little dark. A blow drives blood in from the edges, a weak heart makes it beat, and the last hour turns it black.
#include "common.gdshaderinc"
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float hour = 0.0;

void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c * vec2(1.05, 0.95));
	float rim = smoothstep(0.30, 0.78, r);
	// Two beats close together, then a rest
	float beat = fract(TIME * 1.15);
	float thump = exp(-beat * 9.0) + 0.7 * exp(-abs(beat - 0.24) * 14.0);
	float e = max(hurt, low * (0.68 + 0.32 * thump));
	float veins = 0.0;
	if (e > 0.02) {
		vec2 q = c * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
		q += (vec2(fbm(q * 4.0), fbm(q * 4.0 + 21.0)) - 0.5) * 0.35;
		veins = pow(1.0 - abs(fbm(q * 7.0) * 2.0 - 1.0), 9.0) * smoothstep(0.36, 0.72, r) * e;
	}
	vec3 col = mix(vec3(0.0), vec3(0.30, 0.0, 0.0), clamp(e * 1.6, 0.0, 1.0));
	col = mix(col, vec3(0.10, 0.0, 0.02), hour) + vec3(0.10, 0.0, 0.0) * veins;
	COLOR = vec4(col, clamp(rim * (0.34 + e * 0.75 + hour * 0.45) + veins * 0.30, 0.0, 0.92));
}
