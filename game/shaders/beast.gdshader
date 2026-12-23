shader_type spatial;
render_mode cull_disabled;
// Crows and hares: wings beat, legs gather and stretch, ears fold back. What moves is painted into the vertex colours.
#include "common.gdshaderinc"
uniform vec3 coat : source_color = vec3(0.012, 0.013, 0.017);
uniform vec3 sheen : source_color = vec3(0.06, 0.08, 0.14);
uniform float fur = 0.0;
instance uniform float moving = 0.0;
instance uniform float beat = 0.0; // the phase, wound on by life.gd
varying vec3 at;

void vertex() {
	at = VERTEX;
	float wing = COLOR.r * (1.0 - fur);
	// down strokes bend the hand of the wing up, up strokes fold it
	float a = sin(beat - wing * 1.1) * 0.85 * moving + 0.10;
	VERTEX.y += wing * abs(VERTEX.x) * sin(a) * 1.05;
	VERTEX.x *= 1.0 - wing * (1.0 - cos(a)) * 0.55;
	// a bound: hind legs swing forward under the belly while the fore legs reach
	float fore = COLOR.g * sin(beat) * 0.95 * moving, hind = COLOR.b * sin(beat + 2.2) * 1.05 * moving;
	float hz = -0.10, bz = 0.14; // shoulder and hip, along the body
	vec2 f = vec2(VERTEX.z - hz, VERTEX.y - 0.165), h = vec2(VERTEX.z - bz, VERTEX.y - 0.175);
	f = mat2(vec2(cos(fore), sin(fore)), vec2(-sin(fore), cos(fore))) * f;
	h = mat2(vec2(cos(hind), sin(hind)), vec2(-sin(hind), cos(hind))) * h;
	if (COLOR.g > 0.0) { VERTEX.z = f.x + hz; VERTEX.y = f.y + 0.165; }
	if (COLOR.b > 0.0) { VERTEX.z = h.x + bz; VERTEX.y = h.y + 0.175; }
	// the back arches with it, and the ears lie down
	VERTEX.y += fur * moving * sin(beat + 1.0) * 0.022 * cos(VERTEX.z * 9.0);
	VERTEX.z += fur * COLOR.r * moving * 0.07;
	VERTEX.y -= fur * COLOR.r * moving * 0.05;
}

void fragment() {
	float barbs = vnoise(vec2(at.x * 260.0, at.z * 60.0)) * 0.6 + vnoise(vec2(at.x * 90.0 + at.y * 40.0, at.z * 420.0)) * 0.4;
	float hair = vnoise(vec2(at.x * 420.0 + at.y * 300.0, at.z * 95.0));
	vec3 tips = mix(coat, vec3(0.03, 0.028, 0.026), fur * smoothstep(0.55, 0.9, COLOR.r)); // black ear tips
	ALBEDO = tips * mix(0.7 + 0.6 * barbs, 0.72 + 0.4 * hair, fur) * mix(0.45, 1.0, COLOR.a);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO += sheen * edge * (1.0 - fur) * barbs;
	// the eye
	float eye = smoothstep(0.0085, 0.0065, length(vec2(at.z + 0.2, at.y - 0.246))) * fur * step(0.02, abs(at.x));
	ALBEDO = mix(ALBEDO, vec3(0.01), eye);
	ROUGHNESS = mix(mix(0.38, 0.6, barbs), mix(0.95, 0.1, eye), fur);
	SPECULAR = 0.4;
	RIM = 0.06 * fur;
}
