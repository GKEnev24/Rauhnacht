// Plate armor that has been through a war: hammered by hand, dented, scratched where blades slid off, brown in the corners
// where no rag reaches, with snow on the shoulders and blood where it was earned.
#include "common.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.55, 0.56, 0.58);
uniform float brass = 0.0;
instance uniform float settled = 0.5;
instance uniform float gore = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

float beaten(vec2 p) {
	// Facets the size of a thumb from the hammer, and a few real dents
	return vnoise(p * 46.0) * 0.0007 + vnoise(p * 21.0 + 7.0) * 0.0011 + smoothstep(0.80, 0.97, vnoise(p * 11.0 + 3.0)) * -0.0045;
}

void fragment() {
	vec2 p = UV2;
	float e = 0.002;
	float h = beaten(p);
	vec2 slope = vec2(beaten(p + vec2(e, 0.0)) - h, beaten(p + vec2(0.0, e)) - h) / e;
	// Long thin scratches in two directions
	float cuts = smoothstep(0.86, 0.95, vnoise(vec2(p.x * 13.0 + p.y * 9.0, (p.y - p.x * 0.7) * 620.0))) * smoothstep(0.45, 0.7, vnoise(p * 17.0));
	cuts = max(cuts, smoothstep(0.88, 0.96, vnoise(vec2(p.x * 11.0 - p.y * 7.0, (p.y + p.x * 0.5) * 540.0 + 40.0))) * smoothstep(0.5, 0.75, vnoise(p * 14.0 + 9.0)));
	NORMAL_MAP = vec3(clamp(vec2(0.5) - slope * 2.2 + cuts * 0.05, 0.0, 1.0), 1.0);
	float shade = COLOR.r;
	float stain = fbm(p * 19.0 + 2.0);
	float rust = smoothstep(0.50, 0.74, stain + (1.0 - shade) * 0.34) * (1.0 - brass) * (1.0 - cuts);
	vec3 c = tint * (0.80 + 0.34 * fbm(p * 7.0)) * mix(0.55, 1.0, shade) + cuts * 0.14;
	c = mix(c, vec3(0.105, 0.048, 0.022) * (0.6 + 0.9 * vnoise(p * 160.0)), rust * 0.72);
	float spot = smoothstep(0.0, 0.05, fbm(p * 12.0 + 3.0) - mix(0.84, 0.60, gore)) * step(0.01, gore);
	c = mix(c, vec3(0.030, 0.0045, 0.0035), spot * 0.9);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float s = settled * smoothstep(0.62, 0.95, up) * smoothstep(0.42, 0.66, fbm(p * 60.0) + 0.1) * smoothstep(1.0, 1.3, at.y) * 0.7;
	ALBEDO = mix(c, vec3(0.70, 0.75, 0.82), s);
	METALLIC = (1.0 - rust * 0.85) * (1.0 - spot) * (1.0 - s);
	ROUGHNESS = clamp(0.30 + 0.20 * stain + rust * 0.45 - cuts * 0.08 + s * 0.5, 0.1, 1.0);
	SPECULAR = 0.5;
	AO = mix(0.35, 1.0, shade);
	AO_LIGHT_AFFECT = 0.4;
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
