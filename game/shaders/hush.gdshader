shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;
// Snow and night in the shape of someone. dissolve 0 = whole, 1 = gone; warm turns it to firelight.
#include "common.gdshaderinc"
instance uniform float dissolve = 0.0;
instance uniform float warm = 0.0;
varying vec3 lpos;
varying float hgt;

void vertex() {
	lpos = VERTEX;
	float low = clamp(1.0 - VERTEX.y / 2.6, 0.0, 1.0);
	float t = TIME * 0.9;
	VERTEX.x += (sin(t + VERTEX.y * 2.1) * 0.09 + sin(t * 2.3 + VERTEX.z * 4.0) * 0.04) * (0.15 + low);
	VERTEX.z += cos(t * 0.8 + VERTEX.y * 1.7) * 0.08 * (0.15 + low);
	hgt = low;
}

void fragment() {
	float n = fbm(lpos.xy * 3.2 + vec2(lpos.z * 2.0, -TIME * 0.35));
	float edge = n - dissolve * 1.15 - hgt * hgt * 0.42 + 0.10;
	if (edge < 0.0) discard;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	vec3 cold = mix(vec3(0.016, 0.024, 0.05), vec3(0.10, 0.17, 0.30), n * 0.7);
	ALBEDO = mix(cold, vec3(0.75, 0.55, 0.38), warm);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	vec3 glow = mix(vec3(0.22, 0.42, 0.85), vec3(1.0, 0.62, 0.26), warm);
	EMISSION = glow * (rim * mix(0.42, 0.9, warm) + smoothstep(0.10, 0.0, edge) * (0.8 + warm * 2.0)) * (0.55 + warm);
}
