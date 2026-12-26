// Fir boughs near, middle and far: snow on top, wind, soft light through the needles.
#include "common.gdshaderinc"
#include "band.gdshaderinc"
global uniform float wind_strength;
global uniform vec3 hero_pos;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cut = 0.42;
uniform float sway = 1.0;
uniform float snow = 1.0;
uniform float boost = 0.05;
uniform float opens = 1.0; // 0 for the one he drags home himself
uniform float picture = 0.0; // 1 for the far tree, a photograph on two crossed cards
varying vec3 wpos;
varying float seed;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	ring = ringed(root, CAMERA_POSITION_WORLD);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = fract(root.x * 0.137 + root.z * 0.311);
	float t = TIME * (0.9 + wind_strength);
	float bend = (sin(t * 0.8 + root.x * 0.05 + root.z * 0.04) * 0.5 + 0.7) * wind_strength * VERTEX.y * VERTEX.y * 0.0011;
	float flutter = sin(t * 3.1 + wpos.x * 1.7 + wpos.z * 1.3 + VERTEX.y) * 0.035 * wind_strength * COLOR.r;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(bend + flutter, flutter * 0.6, bend * 0.3)) * sway;
	if (ring.x >= 1.0 || ring.y <= 0.0) VERTEX = vec3(0.0);
}

void fragment() {
	if (outside(FRAGCOORD.xy, ring)) discard;
	vec4 a = texture(albedo_tex, UV);
	// keep far boughs from thinning out in the mipmaps
	float lod = textureQueryLod(albedo_tex, UV).x;
	ALPHA = a.a * (1.0 + max(lod, 0.0) * boost);
	// Seen from further off the gaps between needles blur shut; a fine grain keeps the outline ragged and lets the light through
	float grain = vnoise(UV * mix(620.0, 210.0, clamp(lod * 0.33, 0.0, 1.0)));
	ALPHA *= mix(1.0, 0.45 + 0.95 * grain, smoothstep(0.4, 2.2, lod) * (1.0 - picture));
	// a bough against the lens shrinks away needle by needle
	ALPHA *= mix(0.0, 1.0, smoothstep(0.35 + 0.9 * vnoise(UV * 220.0), 1.6, length(VERTEX)));
	// and one between the lens and the man opens up, so that he can always be seen
	vec3 to = (VIEW_MATRIX * vec4(hero_pos + vec3(0.0, 1.1, 0.0), 1.0)).xyz;
	float along = clamp(dot(VERTEX, to) / dot(to, to), 0.0, 1.0);
	float off = length(VERTEX - to * along);
	if (length(to) < 9.0 && along < 0.98 && opens > 0.5) ALPHA *= smoothstep(0.55 + 0.7 * vnoise(UV * 220.0), 1.5, off);
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 vn = normalize(NORMAL);
	// Which way the twig itself lies, whatever way the crown is lit
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_n *= sign(dot(flat_n, -VERTEX));
	float up = (INV_VIEW_MATRIX * vec4(flat_n, 0.0)).y;
	vec3 nm = texture(normal_tex, UV).xyz;
	float lies = nm.z;
	nm.xy = nm.xy * 2.0 - 1.0;
	float deep = mix(0.60, 1.0, COLOR.r);
	float tone = vnoise(wpos.xz * 0.9 + wpos.y * 0.7);
	vec3 c = a.rgb * mix(vec3(0.74, 0.80, 0.80), vec3(1.05, 0.92, 0.78), seed) * (0.70 + 0.55 * tone) * deep;
	// Snow only on what faces the sky, thickest where the needles stand close
	float s = snow * smoothstep(0.52, 0.80, lies + (tone - 0.5) * 0.35 + up * 0.42 - 0.22) * smoothstep(0.05, 0.45, up) * smoothstep(0.35, 0.75, COLOR.r);
	// Bits of snow smaller than a pixel melt into the tone of the crown instead of glittering
	s = mix(s, min(s, 0.42), smoothstep(1.2, 2.6, lod));
	ALBEDO = mix(c, vec3(0.66, 0.71, 0.78), s);
	ROUGHNESS = mix(0.60, 0.85, s);
	SPECULAR = 0.25;
	BACKLIGHT = mix(c * 1.3, vec3(0.10, 0.12, 0.15), s);
	AO = deep;
	AO_LIGHT_AFFECT = 0.30;
	NORMAL = normalize(vn + vec3(nm.x, nm.y, 0.0) * 0.55);
	if (picture > 0.5) {
		// Cards have no boughs of their own: the shape, the light and the snow all come from the photographed normals
		// (and since those blur to nothing far off, the boughs are drawn again in tiers: snow above, gloom beneath)
		float near = 1.0 - smoothstep(3.0, 5.0, lod);
		float tier = vnoise(vec2(UV.x * 150.0 + seed * 40.0, UV.y * 52.0 + seed * 9.0)) * 0.65 + vnoise(vec2(UV.x * 420.0, UV.y * 130.0) + seed * 40.0) * 0.35;
		float fir = smoothstep(0.0, 0.03, a.g - a.r);
		lies = snow * mix(0.24, smoothstep(0.40, 0.68, tier + (nm.y - 0.5) * 0.30), near) * mix(0.26, 0.60, fir);
		float gloom = mix(0.66, 0.36 + 0.72 * smoothstep(0.22, 0.60, tier), near);
		vec3 leafy = mix(vec3(dot(a.rgb, vec3(0.3, 0.6, 0.1))), a.rgb, 0.62) * mix(vec3(0.62, 0.68, 0.68), vec3(0.80, 0.74, 0.70), seed);
		ALBEDO = mix(leafy * gloom, vec3(0.62, 0.67, 0.74), lies);
		ROUGHNESS = 0.85;
		BACKLIGHT = vec3(0.02, 0.03, 0.035);
		AO = 0.75;
		vec3 toward = normalize(vec3(nm.x * 1.1, 0.35 + nm.y * 0.6, 0.55));
		NORMAL = normalize(vec3(toward.x, 0.0, toward.z) + (VIEW_MATRIX * vec4(0.0, toward.y, 0.0, 0.0)).xyz);
	}
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, vec3(UV, 0.0), vec2(vec3(UV, 0.0).x + vec3(UV, 0.0).z * 0.7, vec3(UV, 0.0).y + vec3(UV, 0.0).z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
