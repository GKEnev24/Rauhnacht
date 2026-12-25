// Crows and hares: wings beat, legs gather and stretch, ears fold back. What moves is painted into the vertex colours.
#include "common.gdshaderinc"
uniform vec3 coat : source_color = vec3(0.012, 0.013, 0.017);
uniform vec3 sheen : source_color = vec3(0.06, 0.08, 0.14);
uniform float fur = 0.0;
instance uniform float moving = 0.0;
instance uniform float beat = 0.0; // the phase, wound on by life.gd
varying vec3 at;
#ifdef SHELLS
instance uniform float layers = 14.0;
instance uniform float first = 0.0; // 1 for the hairs, 0 for the skin
varying float shell;
#endif

void vertex() {
	at = VERTEX;
#ifdef SHELLS
	shell = (float(INSTANCE_ID) + first) / layers * step(0.5, first);
	float short_ = max(max(smoothstep(0.3, 0.9, max(COLOR.g, COLOR.b)), COLOR.r), smoothstep(-0.215, -0.265, VERTEX.z));
	VERTEX += normalize(NORMAL + vec3(0.0, -0.35, 0.80) * shell) * 0.014 * mix(1.0, 0.25, short_) * shell;
#endif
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
#ifdef SHELLS
	vec2 grid = vec2(at.z * 0.45 + at.x * 0.31, at.y + at.x * 0.77) * 560.0;
	grid += (vec2(vnoise(grid * 0.11), vnoise(grid * 0.11 + 40.0)) - 0.5) * 9.0;
	vec2 id = floor(grid);
	float tall = hash12(id + 3.0) * 0.55 + 0.45;
	float open_ = smoothstep(0.0125, 0.0105, length(vec2(at.z + 0.205, at.y - 0.268)));
	if (shell > 0.01 && (shell > tall || open_ > 0.5 || length(fract(grid) - 0.5) > 0.62 * (1.0 - shell / tall))) discard;
#endif
	float barbs = vnoise(vec2(at.x * 260.0, at.z * 60.0)) * 0.6 + vnoise(vec2(at.x * 90.0 + at.y * 40.0, at.z * 420.0)) * 0.4;
	float hair = vnoise(vec2(at.x * 420.0 + at.y * 300.0, at.z * 95.0));
	vec3 tips = mix(coat, vec3(0.03, 0.028, 0.026), fur * smoothstep(0.55, 0.9, COLOR.r)); // black ear tips
	ALBEDO = tips * mix(0.7 + 0.6 * barbs, 0.72 + 0.4 * hair, fur) * mix(0.45, 1.0, COLOR.a);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO += sheen * edge * (1.0 - fur) * barbs;
	// the eye
	float eye = smoothstep(0.0085, 0.0065, length(vec2(at.z + 0.205, at.y - 0.268))) * fur * step(0.02, abs(at.x));
	ALBEDO = mix(ALBEDO, vec3(0.01), eye);
	ROUGHNESS = mix(mix(0.38, 0.6, barbs), mix(0.95, 0.1, eye), fur);
	SPECULAR = 0.4;
	RIM = 0.06 * fur;
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, at, vec2(at.x + at.z * 0.7, at.y + at.z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
