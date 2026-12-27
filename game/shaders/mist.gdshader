shader_type fog;
// Mist that lies on the ground, thicker in the hollows and over ice, and drifts. Sun, moon and lamps fall through it.
#include "common.gdshaderinc"
#include "land.gdshaderinc"
uniform float thick = 0.0;

void fog() {
	vec2 w = WORLD_POSITION.xz;
	float over = WORLD_POSITION.y - max(height(w), 0.0);
	vec2 p = w + vec2(TIME * 0.35, TIME * 0.18);
	float bank = smoothstep(0.34, 0.72, fbm(p * 0.045 + 3.0) * 0.65 + fbm(p * 0.16 + over * 0.2) * 0.35);
	float damp = 0.55 + 0.9 * ways(w).b;
	vec2 rim = abs(UVW.xz - 0.5) * 2.0;
	DENSITY = thick * bank * damp * exp(-max(over, 0.0) / 1.7) * smoothstep(1.0, 0.75, max(rim.x, rim.y)) * step(-1.5, over);
	ALBEDO = vec3(0.80, 0.86, 0.96);
}
