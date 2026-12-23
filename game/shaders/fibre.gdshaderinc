// Hair, beards and pelts: light runs along the strands, tips are paler than roots, frost settles on what faces the sky.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float fur = 0.0;
uniform float gain = 1.0;
uniform float cut = 0.36;
uniform float frost = 0.25;
global uniform float wind_strength;
instance uniform vec3 drag = vec3(0.0);
instance uniform float settled = 0.5;
instance uniform float gore = 0.0;
varying vec3 along;
varying float body;

void vertex() {
	// Each strip is held at its root and free at its tip; gusts run over a pelt as over a field of corn
	float tip = 1.0 - UV.y;
	mat3 m = mat3(MODEL_MATRIX);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * (1.4 + 2.4 * wind_strength);
	float wave = 0.55 + 0.45 * sin(t * 1.9 + w.x * 5.0 + w.z * 3.0 + w.y * 6.0) + 0.25 * sin(t * 5.1 + w.y * 17.0 + w.x * 11.0);
	vec3 push = vec3(0.86, 0.05, 0.35) * wind_strength * wave * mix(0.010, 0.022, fur) + drag * mix(0.16, 0.24, fur);
	vec3 n = normalize(m * NORMAL);
	push -= n * min(dot(push, n), 0.0) * 0.95;
	VERTEX += inverse(m) * push * tip * tip;
	// The shadow is cast from under the hair, or every strip would lie in the shade of its neighbour
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * mix(0.022, 0.015, fur);
	}
}

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	// A strip of hair has no back: both sides are lit as the rounded head they lie on
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 t = texture(albedo_tex, UV);
	float lod = textureQueryLod(albedo_tex, UV).x;
	float a = t.a * (1.0 + max(lod, 0.0) * mix(0.16, 0.22, fur));
#if FRINGE == 1
	ALPHA = clamp(a * 1.1, 0.0, 1.0) * smoothstep(0.02, 0.12, a);
#else
	ALPHA = clamp((a - cut - 0.18 * (1.0 - fur)) / max(fwidth(a) * mix(1.4, 1.0, fur), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
#endif
	float strand = hash(floor(UV.x * 420.0)) * 0.6 + hash(floor(UV.x * 1100.0) + 7.0) * 0.4;
	vec3 vc = COLOR.rgb;
	float depth = clamp(dot(vc, vec3(0.333)), 0.0, 1.0);
	vec3 c = t.rgb * mix(vec3(1.0), vc, mix(1.0, 0.7, fur)) * gain * (1.0 + mix(0.36, 0.56, fur) * (strand - 0.5));
	c = min(mix(vec3(dot(c, vec3(0.33))), c, mix(0.70, 1.0, fur)), vec3(0.62));
	c /= 1.0 + max(c - vec3(0.18), vec3(0.0)) * mix(1.5, 0.0, fur);
	c /= 1.0 + fur * max(dot(c, vec3(0.333)) - 0.14, 0.0) * 3.0;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float ice = frost * (0.35 + 1.6 * settled) * smoothstep(0.25, 0.95, up + (strand - 0.5) * 0.7) * smoothstep(0.3, 0.9, depth);
	c = mix(c, mix(vec3(0.62, 0.68, 0.76), vec3(0.40, 0.44, 0.50), fur), ice);
	c = mix(c, vec3(0.030, 0.005, 0.004), fur * smoothstep(1.05 - gore * 0.4, 1.15 - gore * 0.4, hash(floor(UV.x * 90.0) + floor(UV.y * 3.0) * 7.0) + 0.2 * strand) * step(0.01, gore) * 0.85);
	// Black fur still shows its hairs
	ALBEDO = c + fur * 0.016 * strand * depth;
	ROUGHNESS = mix(0.72, 0.8, ice);
	SPECULAR = 0.14;
	AO = mix(0.35, 1.0, depth);
	AO_LIGHT_AFFECT = 0.4;
	// Strips are laid out along the strand, so the second direction of the layout is the way it runs
	along = normalize(BINORMAL + NORMAL * (strand - 0.5) * 0.30);
	body = depth * (1.0 - ice * 0.5);
}

void light() {
	// Kajiya and Kay's hair: a pale sheen off the surface, a second one tinted by the hair, and light that comes through from behind
	vec3 l = normalize(LIGHT);
	float nl = dot(NORMAL, l);
	float soft = clamp((nl + 0.35) / 1.35, 0.0, 1.0);
	float tl = dot(along, l), tv = dot(along, VIEW);
	float k = max(sqrt(max(1.0 - tl * tl, 0.0)) * sqrt(max(1.0 - tv * tv, 0.0)) - tl * tv, 0.0);
	float through = pow(clamp(dot(-l, VIEW), 0.0, 1.0), 4.0) * 0.5;
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * (soft * mix(0.8, 1.0, soft) + through * body) * mix(vec3(1.0), sqrt(max(ALBEDO, vec3(0.0))) * 2.2, 0.35);
	vec3 tint = ALBEDO / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.02);
	SPECULAR_LIGHT += lit * soft * body * (pow(k, 60.0) * 0.035 + pow(k, 12.0) * 0.045 * tint);
}
