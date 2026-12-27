shader_type spatial;
render_mode cull_disabled, diffuse_burley, shadows_disabled;
// Dry grass from where the scanned tufts end (cover.gdshader) to where nobody can tell it from the snow.
#include "common.gdshaderinc"
global uniform float wind_strength;
varying float seed;
varying float up;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = hash12(mod(root.xz, 512.0) * 3.7);
	up = UV.y;
	float d = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	float s = smoothstep(17.0, 33.0, d - seed * 5.0) * smoothstep(94.0, 60.0, d + seed * 14.0);
	// A blade never gets narrower than the picture can draw
	vec3 aside = (COLOR.rgb - 0.5) / 50.0;
	VERTEX += aside * UV.x * (1.0 - 0.7 * UV.y) * clamp(d * 0.022, 0.0, 1.7);
	VERTEX *= s;
	float t = TIME * (1.1 + wind_strength);
	vec3 push = vec3(sin(t * 1.3 + root.x * 0.4 + root.z * 0.3) * 0.5 + 0.6, 0.0, cos(t + root.z * 0.5) * 0.3) * wind_strength * 0.35;
	VERTEX += inverse(mat3(MODEL_MATRIX) + mat3(0.00001)) * (push * up * up * 0.5 * s);
}

void fragment() {
	vec3 straw = mix(vec3(0.20, 0.145, 0.085), vec3(0.40, 0.31, 0.19), seed) * mix(0.55, 1.05, up);
	ALBEDO = mix(straw, vec3(0.66, 0.70, 0.77), smoothstep(0.62, 1.0, up) * 0.45 + smoothstep(0.25, 0.0, up) * 0.6);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = straw * 0.4;
}
