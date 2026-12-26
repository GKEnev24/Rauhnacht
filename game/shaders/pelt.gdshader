shader_type spatial;
// A pelt on a wall or on the floor: short hair that lies away from the spine, darker along the back, pale and thin at the edge.
// The spine runs along x, the hair grows along z.
#include "common.gdshaderinc"
uniform vec3 back = vec3(0.10, 0.10, 0.10);
uniform vec3 belly = vec3(0.30, 0.28, 0.26);
uniform float seed = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = at.xz;
	float side = clamp(abs(p.y) / 0.62, 0.0, 1.0);
	// Locks bend as they fall away from the spine
	float bend = (fbm(p * 3.0 + seed) - 0.5) * 0.22;
	vec2 q = vec2(p.x + bend + sign(p.y) * p.y * 0.35, p.y);
	float hair = vnoise(vec2(q.x * 260.0, q.y * 16.0) + seed) * 0.6 + vnoise(vec2(q.x * 120.0, q.y * 7.0) + seed * 2.0) * 0.4;
	float lock_ = fbm(vec2(q.x * 26.0, q.y * 5.0) + seed);
	float pale = smoothstep(0.35, 0.95, side + (lock_ - 0.5) * 0.5);
	vec3 c = mix(back, belly, pale);
	ALBEDO = c * (0.45 + 0.75 * hair) * (0.70 + 0.55 * lock_);
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	// Each lock catches the light from its own side
	vec3 t = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(0.001));
	NORMAL = normalize(NORMAL + t * (hair - 0.5) * 0.5 + (lock_ - 0.5) * 0.35 * cross(NORMAL, t));
	BACKLIGHT = c * 0.12;
}
