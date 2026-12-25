// The smith's mare: short winter coat, mane and tail, blanket, leather and iron. Everything on her moves with the same bones.
// Vertex colours: green the fore legs, blue the hind legs, alpha the shade; red how loosely hair hangs, or what the tack is made of.
#include "common.gdshaderinc"
uniform int part = 0; // 0 hide, 1 hair, 2 tack
uniform vec3 coat : source_color = vec3(0.135, 0.066, 0.034);
uniform vec3 dark : source_color = vec3(0.030, 0.022, 0.018);
uniform vec3 wool : source_color = vec3(0.23, 0.045, 0.035);
instance uniform float moving = 0.0;
instance uniform float run = 0.0;    // 0 walk and trot, legs across from each other; 1 gallop
instance uniform float beat = 0.0;
instance uniform float graze = 0.0;
varying vec3 at;
varying vec4 paint;
varying float up;

vec3 about_x(vec3 p, float y, float z, float a) {
	vec2 q = vec2(p.y - y, p.z - z);
	return vec3(p.x, y + q.x * cos(a) - q.y * sin(a), z + q.x * sin(a) + q.y * cos(a));
}

void vertex() {
	at = VERTEX;
	paint = COLOR;
	up = NORMAL.y;
	vec3 p = VERTEX;
	float side = step(0.0, p.x);
	float reach = moving * mix(0.62, 1.0, run);
	if (part == 0 && COLOR.g > 0.0) {
		float ph = beat + side * mix(PI, 0.75, run);
		float knee = smoothstep(0.66, 0.50, p.y);
		p = about_x(p, 0.55, -0.525, knee * (0.12 + max(cos(ph), 0.0) * 1.15) * reach);
		p = about_x(p, 1.12, -0.49, COLOR.g * (sin(ph) * -0.66 - 0.06) * reach);
	}
	if (part == 0 && COLOR.b > 0.0) {
		float ph = beat + mix(PI, 2.6, run) + side * mix(PI, 0.65, run);
		float hock = smoothstep(0.70, 0.54, p.y);
		p = about_x(p, 0.60, 0.70, -hock * (0.08 + max(cos(ph), 0.0) * 0.80) * reach);
		p = about_x(p, 1.12, 0.58, COLOR.b * (sin(ph) * -0.60 + 0.04) * reach);
	}
	p = about_x(p, 1.15, 0.0, sin(beat + 0.6) * 0.065 * moving * run);
	float legs = part == 0 ? COLOR.g + COLOR.b : 0.0;
	float neck = smoothstep(-0.45, -0.95, at.z) * step(legs, 0.01);
	p = about_x(p, 1.35, -0.50, neck * ((-sin(beat + 0.9) * 0.14 + 0.16) * moving * run + sin(beat * 2.0) * 0.035 * moving + graze * 0.55 + sin(TIME * 0.7) * 0.02));
	p.y += (sin(beat + 2.0) * 0.085 * run + sin(beat * 2.0 + 0.6) * 0.022 * (1.0 - run)) * moving;
	if (part == 1) {
		float loose = COLOR.r, wave = sin(beat * 1.3 + at.y * 7.0 + at.x * 21.0) * 0.5 + sin(TIME * 2.6 + at.y * 9.0 + at.z * 4.0) * 0.5;
		p.z += loose * moving * run * 0.30 + loose * wave * 0.022;
		p.y += loose * moving * run * (0.20 + wave * 0.06);
		p.x += loose * wave * 0.030;
	}
	VERTEX = p;
}

void fragment() {
	vec3 c;
	float rough = 0.6, metal = 0.0, clump = fbm(vec2(at.z * 5.0, at.y * 4.0 + at.x * 3.0));
	if (part == 0) {
		float hair = vnoise(vec2(at.x * 190.0 + at.y * 260.0, at.z * 60.0)) * 0.55 + vnoise(vec2(at.x * 420.0 + at.y * 520.0, at.z * 130.0)) * 0.45;
		float leg = max(paint.g, paint.b), low = smoothstep(0.72, 0.50, at.y) * step(0.05, leg);
		c = mix(coat, coat * vec3(1.35, 1.25, 1.15), smoothstep(1.05, 0.80, at.y) * (1.0 - low) * 0.5);
		c *= 0.78 + 0.34 * clump;
		c = mix(c, dark, low * 0.92);
		// One white sock behind, a star and a strip on the face, a dark soft nose
		c = mix(c, vec3(0.55, 0.52, 0.48), smoothstep(0.30, 0.26, at.y + 0.02 * clump) * step(0.05, paint.b) * step(0.0, at.x));
		float face = smoothstep(-1.02, -1.10, at.z);
		float line = at.y - (1.90 + (at.z + 1.14) * 1.02);
		c = mix(c, vec3(0.62, 0.59, 0.54), face * smoothstep(0.026, 0.016, abs(at.x) + 0.010 * clump) * smoothstep(0.03, 0.06, line) * smoothstep(-1.60, -1.50, at.z));
		float nose = smoothstep(-1.50, -1.58, at.z);
		c = mix(c, dark * 1.4, nose * 0.85);
		vec3 off = at - vec3(sign(at.x) * 0.090, 1.900, -1.146);
		float ring = length(off * vec3(0.45, 1.25, 1.0)), ball = smoothstep(0.0205, 0.0180, ring) * step(at.z, -1.0);
		c *= 1.0 - 0.7 * smoothstep(0.034, 0.022, ring) * step(at.z, -1.0);
		c *= 1.0 - 0.8 * smoothstep(0.012, 0.007, length(vec2(at.z + 1.583, at.y - 1.520))) * step(0.03, abs(at.x)); // nostrils
		c = mix(c, vec3(0.022, 0.011, 0.006), ball);
		float hoof = smoothstep(0.075, 0.066, at.y);
		c = mix(c, vec3(0.055, 0.045, 0.038) * (0.7 + 0.6 * vnoise(vec2(at.x * 90.0 + at.z * 90.0, at.y * 14.0))), hoof);
		c *= (0.62 + 0.55 * hair) * mix(0.55, 1.0, paint.a);
		rough = mix(mix(0.50, 0.68, hair), 0.05, ball);
		rough = mix(rough, 0.45, hoof);
		NORMAL = normalize(NORMAL + (hair - 0.5) * 0.10 * (1.0 - ball));
	} else if (part == 1) {
		float strand = vnoise(vec2(at.x * 260.0 + at.z * 240.0, at.y * 9.0));
		c = dark * (0.7 + 1.5 * strand) * paint.a + coat * 0.10 * strand;
		rough = 0.52;
		ALPHA = 1.0 - smoothstep(0.70, 1.0, paint.r) * step(strand, 0.55);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else if (paint.r < 0.25) {
		// Wool, woven, with two pale stripes along the border
		vec2 w = vec2(at.z * 330.0, (at.y + abs(at.x)) * 330.0);
		float thread = 0.5 + 0.5 * sin(w.x) * sin(w.y);
		float edge = min(abs(at.z + 0.34), abs(at.z - 0.40));
		c = mix(wool, vec3(0.50, 0.43, 0.32), smoothstep(0.050, 0.046, edge) * smoothstep(0.022, 0.026, edge));
		c *= (0.55 + 0.6 * thread) * (0.75 + 0.4 * clump);
		rough = 0.95;
	} else if (paint.r < 0.75) {
		float grain = vnoise(vec2(at.x * 160.0 + at.z * 120.0, at.y * 160.0)), worn = smoothstep(0.45, 0.75, clump);
		c = mix(vec3(0.085, 0.040, 0.020), vec3(0.19, 0.10, 0.052), worn * 0.6 + grain * 0.3);
		rough = mix(0.38, 0.62, grain);
	} else {
		c = vec3(0.32, 0.30, 0.28) * (0.6 + 0.5 * clump);
		rough = 0.42;
		metal = 0.9;
	}
	float snow = smoothstep(0.80, 1.0, up) * smoothstep(0.62, 0.80, clump) * 0.35 * float(part != 1);
	ALBEDO = mix(c, vec3(0.62, 0.66, 0.72), snow);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	RIM = part == 0 ? 0.18 : 0.0;
	RIM_TINT = 0.7;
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
