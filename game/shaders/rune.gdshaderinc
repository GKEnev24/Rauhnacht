// Cut signs with cold fire in them: it runs along the grooves in veins, gathers, sinks and flares up again.
#include "common.gdshaderinc"
uniform vec3 glow : source_color = vec3(0.35, 0.75, 1.0);
uniform float power = 4.0;
uniform float steel = 0.0; // 1 for the edge of a blade: bare metal, and the fire only licks over it
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 q = vec2(at.y * 16.0 - TIME * 0.55, (at.z + at.x) * 16.0);
	q += (vec2(fbm(q * 0.6 + TIME * 0.2), fbm(q * 0.6 + 17.0 - TIME * 0.16)) - 0.5) * 2.6;
	float vein = pow(1.0 - abs(vnoise(q) * 2.0 - 1.0), 5.0);
	float fine = pow(1.0 - abs(vnoise(q * 2.7 + 5.0) * 2.0 - 1.0), 7.0);
	float breath = 0.75 + 0.25 * sin(TIME * 1.7 + at.y * 5.0);
	float fire = (vein + fine * 0.6) * breath;
	fire *= sign_(q, at, TIME);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.06, 0.08, 0.10), vec3(0.52, 0.55, 0.60), steel);
	METALLIC = mix(0.2, 1.0, steel);
	ROUGHNESS = mix(0.5, 0.22, steel);
	// Hottest where the veins meet: there it goes to white
	EMISSION = mix(glow, vec3(1.0), clamp(fire - 0.75, 0.0, 0.6)) * power * (mix(0.30, 0.03, steel) + fire * 0.9 + rim * 0.12);
}
