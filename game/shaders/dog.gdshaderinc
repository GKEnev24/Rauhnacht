// A dog's coat. Bones move him (paws.gd); the points come here already moved, so each one carries where it lies on the standing dog:
// UV2 = (forward, up), CUSTOM0 = (across, how far out in the coat). UV: the scan's colours and wrinkles, the same for both sides.
// Vertex colours: red how long the hair is, green the bare nose, blue ears.
#include "common.gdshaderinc"
uniform int coat = 0; // the order of Paws.COATS
uniform sampler2D paint_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_n : hint_normal, filter_linear_mipmap_anisotropic;
instance uniform float snow = 0.0; // what has settled on the back
varying vec3 at;   // x across, y up, z forward
varying vec4 paint;
varying float shell;
varying float up;

void vertex() {
	at = vec3(CUSTOM0.x, 1.0 - UV2.y, UV2.x);
	shell = 1.0 - CUSTOM0.y;
	paint = COLOR;
	up = NORMAL.y;
}

float blot(vec3 p, vec3 c, vec3 r) { return length((p - c) / r); }

// Tongue and gums: the scan has them redder than any hair, and only here.
float bare(vec3 made) {
	return smoothstep(0.60, 0.75, made.b / (made.g + 0.001)) * smoothstep(1.7, 2.2, made.r / (made.g + 0.001)) * smoothstep(0.07, 0.15, made.r) * step(0.60, at.z) * step(at.y, 0.665);
}

// The colour of the hair at a point. made: what the scanned dog had there, and how much light gets in; band: one hair against the next.
vec3 dye(vec4 scan, float band) {
	vec3 made = scan.rgb;
	vec3 p = vec3(abs(at.x), at.yz);
	float lum = dot(made, vec3(0.35, 0.50, 0.15));
	// The scan knows best where he is tan and where he is black
	float tan_ = smoothstep(0.045, 0.17, lum);
	float rag = (vnoise(vec2(p.z * 26.0, p.y * 30.0 + p.x * 19.0)) - 0.5) * 0.030 + (vnoise(vec2(p.z * 120.0, p.y * 90.0 + p.x * 70.0)) - 0.5) * 0.014;
	float wide = fbm(vec2(p.z * 6.0 + 3.0, p.y * 7.0 + p.x * 5.0));
	float eye = length((p - vec3(0.0600, 0.744, 0.5800)) / vec3(1.0, 0.72, 1.15));
	float black_ = (1.0 - tan_) * step(0.55, p.y);
	float mask = max(black_ * smoothstep(0.50, 0.56, p.z + rag) * smoothstep(0.80, 0.765, p.y), smoothstep(0.600, 0.640, p.z + rag) * step(0.55, p.y)); // the muzzle, and up round the eyes
	float socket = black_ * smoothstep(0.052, 0.026, eye);
	float leg = smoothstep(0.36, 0.28, p.y + rag);
	vec3 c = made * 0.80;
	if (coat == 1) { // black, with a little rust where the light has bleached it
		c = mix(vec3(0.0135, 0.0125, 0.0130), vec3(0.030, 0.021, 0.016), wide * 0.7) * (0.75 + 0.6 * band);
		c = mix(c, vec3(0.17, 0.155, 0.14), smoothstep(0.622, 0.600, p.y + rag) * step(0.56, p.z) * 0.55 * band);
	} else if (coat == 2) { // the grey of wolves: every hair light and dark by turns
		vec3 light = mix(vec3(0.36, 0.325, 0.28), vec3(0.50, 0.47, 0.43), smoothstep(0.50, 0.36, p.y)), deep = vec3(0.050, 0.047, 0.046);
		c = mix(mix(deep, light * 0.62, 0.30 + 0.5 * band), light * (0.70 + 0.4 * band), tan_ * 0.85);
		c = mix(c, vec3(0.055, 0.050, 0.048), max(mask * smoothstep(0.655, 0.675, p.y) * 0.62, socket * 0.7));
		c = mix(c, vec3(0.52, 0.49, 0.45), mask * smoothstep(0.665, 0.645, p.y) * 0.6);
	} else if (coat == 3) { // a mountain dog: black, rust and white
		vec3 black = vec3(0.0125, 0.0115, 0.0120) * (0.75 + 0.6 * band), rust = vec3(0.225, 0.080, 0.025) * (0.7 + 0.5 * band), white = vec3(0.60, 0.575, 0.535) * (0.80 + 0.3 * band);
		c = mix(black, rust, max(smoothstep(0.345, 0.325, p.y + rag * 1.5), max(smoothstep(1.06, 0.94, blot(p, vec3(0.040, 0.775, 0.588), vec3(0.013, 0.012, 0.030)) + rag * 9.0), smoothstep(1.12, 0.88, blot(p, vec3(0.085, 0.655, 0.530), vec3(0.060, 0.042, 0.082)) + rag * 16.0 + (wide - 0.5) * 0.5))));
		c = mix(c, rust, smoothstep(0.105, 0.09, abs(p.x - 0.085) + abs(p.y - 0.47) * 0.45 + rag) * smoothstep(0.29, 0.32, p.z) * step(p.y, 0.56));
		float strip = smoothstep(0.007, -0.007, p.x - 0.010 - 0.030 * smoothstep(0.585, 0.625, p.z) + rag * 0.5) * smoothstep(0.50, 0.53, p.z) * step(0.60, p.y);
		float bib = smoothstep(0.012, -0.012, p.x - 0.060 - 0.030 * smoothstep(0.62, 0.50, p.y) + rag * 1.5) * smoothstep(0.255, 0.300, p.z) * smoothstep(0.645, 0.625, p.y);
		c = mix(c, white, max(max(strip, bib), smoothstep(0.110, 0.090, p.y + rag * 1.6) * step(-0.45, p.z)));
		c = mix(c, white, smoothstep(-0.655, -0.680, p.z + rag));
	} else if (coat == 4) { // white, ivory on ears and back
		c = mix(vec3(0.62, 0.595, 0.55), vec3(0.56, 0.47, 0.35), smoothstep(0.35, 0.8, wide) * 0.45 * smoothstep(0.45, 0.62, p.y) + paint.b * 0.45) * (0.80 + 0.26 * band);
	} else if (coat == 5) { // a red hound with a dark mask
		c = mix(vec3(0.118, 0.044, 0.019), vec3(0.225, 0.100, 0.046), smoothstep(0.58, 0.36, p.y) * 0.8 + 0.25 * wide) * (0.70 + 0.55 * band);
		c = mix(c, vec3(0.022, 0.015, 0.012), max(mask * 0.9, paint.b * 0.8));
	} else if (coat == 6) { // brindled
		// Thin dark licks running down from the back, each broken off and bent by its own chance
		vec3 q = vec3(at.x, p.yz);
		float along = mix(p.z + 0.22 * abs(p.y - 0.52), p.y * 0.8 + p.x * 0.3, max(leg, step(0.52, p.z)));
		float bent = (vnoise(vec2(q.z * 11.0, q.y * 9.0 + q.x * 7.0)) - 0.5) * 0.060 + (vnoise(vec2(q.z * 34.0, q.y * 21.0 + q.x * 17.0)) - 0.5) * 0.022;
		float ribs = sin((along + bent) * 300.0);
		float torn = vnoise(vec2(q.z * 46.0 + 5.0, q.y * 15.0 + q.x * 12.0)) - 0.5;
		float dark_ = smoothstep(-0.5, 0.75, ribs + torn * 2.6 + (wide - 0.45) * 2.4 + (band - 0.5) * 1.1);
		c = mix(vec3(0.150, 0.070, 0.030), vec3(0.030, 0.020, 0.016), dark_ * 0.86) * (0.70 + 0.55 * band);
		c = mix(c, vec3(0.018, 0.014, 0.013), mask * 0.92);
		c = mix(c, vec3(0.56, 0.53, 0.49) * (0.8 + 0.3 * band), smoothstep(1.1, 0.9, blot(p, vec3(0.0, 0.47, 0.37), vec3(0.045, 0.085, 0.08)) + rag * 8.0));
	} else if (coat == 7) { // a pied hunting dog: liver on white, and freckles
		vec3 white = vec3(0.58, 0.555, 0.515) * (0.80 + 0.3 * band), liver = vec3(0.090, 0.034, 0.016) * (0.70 + 0.6 * band);
		float s = vnoise(vec2(p.z * 3.6 + 1.3, p.y * 2.6 + at.x * 3.0 + 5.2)) + rag * 1.6;
		float head_ = smoothstep(0.44, 0.47, p.z + rag) * step(0.58, p.y) * smoothstep(0.006, 0.020, p.x - 0.018 * smoothstep(0.54, 0.62, p.z) + rag * 0.4);
		float freckle = smoothstep(0.66, 0.74, vnoise(vec2(p.z * 62.0 + p.x * 20.0, p.y * 58.0 + p.x * 33.0)) + 0.10 * leg) * smoothstep(0.54, 0.46, p.z);
		c = mix(white, liver, max(max(smoothstep(0.56, 0.585, s) * (1.0 - leg), head_), freckle * 0.75));
	} else {
		c *= 0.72 + 0.50 * band;
	}
	// Tongue, nose, lids and lips are not hair and keep their colour
	if (coat >= 4) c = mix(c, c * vec3(0.30, 0.25, 0.23), socket * 0.75);
	float shut = 1.0 - scan.a;
	if (coat > 0) c = mix(c * mix(1.0, 0.45, smoothstep(0.25, 0.75, shut)), vec3(0.014, 0.011, 0.011), smoothstep(0.42, 0.70, shut) * step(0.56, p.z) * step(p.y, 0.69)); // lips
	c = mix(c, made * 0.75, bare(made));
	return mix(c, vec3(0.012, 0.010, 0.010), max(paint.g, smoothstep(0.0265, 0.0190, eye)));
}

float strands(out vec2 id, out float off) {
	// Hairs stand on a grid laid along the body, no two rows straight, none in the middle of its square; finer on the face
	float cell = 1.0 / mix(0.00105, 0.00185, smoothstep(0.10, 0.45, paint.r));
	vec3 g = vec3(at.x, at.y, at.z * 0.45) * cell;
	vec2 grid = vec2(g.z + g.x * 0.31, g.y + g.x * 0.77);
	grid += (vec2(vnoise(grid * 0.11), vnoise(grid * 0.11 + 40.0)) - 0.5) * 9.0 + (vec2(vnoise(grid * 0.43 + 7.0), vnoise(grid * 0.43 + 80.0)) - 0.5) * 2.4;
	id = floor(grid);
	off = length(fract(grid) - 0.5 + (vec2(hash12(id + 11.0), hash12(id + 23.0)) - 0.5) * 0.55);
	return hash12(id + 3.0) * 0.55 + 0.45;
}
