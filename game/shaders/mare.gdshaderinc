// A horse: short winter coat, mane and tail, blanket, leather and iron. Bones move her (steed.gd); the points come here already
// moved, so each one carries where it lies on the standing horse: UV = (forward, up), UV2 = (across, along a hair).
// Vertex colours: hide: red bare skin, green lower leg, blue hoof, alpha shade; hair: red how loosely it hangs, green across the lock;
// harness: red what it is made of.
#include "common.gdshaderinc"
uniform int part = 0; // 0 hide, 1 hair, 2 tack
uniform vec3 coat : source_color = vec3(0.300, 0.138, 0.062);
uniform vec3 dark : source_color = vec3(0.050, 0.037, 0.031);
uniform float low = 0.93;    // how dark the legs are
uniform float blaze = 1.0;   // how wide the white on the face
uniform float sock = 1.0;    // one white foot behind
uniform float socks = 0.0;   // white on all four legs, up to this height
uniform float pinto = 0.0;   // how much of the coat is white
uniform float seed = 0.0;    // where the white lies
uniform float dapple = 0.0;
uniform vec3 wool : source_color = vec3(0.23, 0.045, 0.035);
instance uniform float moving = 0.0;
instance uniform float run = 0.0;    // 1: a full gallop
instance uniform float beat = 0.0;
varying vec3 at;   // x across, y up, z backwards
varying vec4 paint;
varying float up;

// White patches with firm edges, that run on over the back from one side to the other; the head keeps its colour, the legs do not.
float white(vec3 p) {
	if (pinto <= 0.0) return 0.0;
	float n = vnoise(vec2(p.z * 1.9 + seed, p.y * 1.7 + p.x * 0.6 + seed * 1.7)) * 0.62 + vnoise(vec2(p.z * 1.7 - seed, p.x * 2.6 + seed * 0.6)) * 0.38;
	n += (vnoise(p.zy * 9.0 + p.x * 4.0) - 0.5) * 0.06 + (vnoise(vec2(p.y * 34.0, p.z * 130.0)) - 0.5) * 0.03;
	n -= smoothstep(-0.70, -1.02, p.z) * 0.45;
	return smoothstep(-0.012, 0.012, n - (1.0 - pinto));
}

void vertex() {
	at = vec3(UV2.x, 1.0 - UV.y, -UV.x);
	paint = COLOR;
	up = NORMAL.y;
	if (part == 1) {
		float loose = COLOR.r, wave = sin(beat * 1.0 + at.y * 7.0 + at.x * 21.0) * 0.5 + sin(TIME * 2.6 + at.y * 9.0 + at.z * 4.0) * 0.5;
		// The mane streams back and up; the tail has bones for that and only ripples
		float mane = step(at.z, 0.0);
		VERTEX.z -= loose * moving * run * 0.20 * mane + loose * wave * 0.016 * (1.0 + run);
		VERTEX.y += loose * moving * run * (0.15 + wave * 0.05) * mane;
		VERTEX.x += loose * wave * mix(0.020, 0.040, run);
	}
}

void fragment() {
	vec3 c;
	float rough = 0.6, metal = 0.0, clump = fbm(vec2(at.z * 5.0, at.y * 4.0 + at.x * 3.0));
	if (part == 0) {
		// The hairs lie backwards on the body and downwards on the legs
		vec2 lie = mix(vec2(at.y + at.x * 0.8, at.z), vec2(at.z + at.x, at.y), paint.g);
		float near = clamp(1.5 + VERTEX.z * 0.32, 0.0, 1.0);
		float hair = mix(0.5, vnoise(lie * vec2(420.0, 46.0)) * 0.55 + vnoise(lie * vec2(860.0, 100.0)) * 0.45, near);
		float legs = paint.g;
		// Darker along the back, lighter towards the belly and the flanks
		c = mix(coat * 0.80, coat * vec3(1.45, 1.38, 1.30), smoothstep(1.48, 0.92, at.y) * (1.0 - legs) * 0.65);
		c *= 0.82 + 0.28 * clump;
		c *= mix(1.0, 0.72 + 0.75 * smoothstep(0.45, 0.75, vnoise(vec2(at.z * 15.0, (at.y + abs(at.x)) * 15.0))), dapple * (1.0 - legs));
		c = mix(c, dark, legs * low);
		vec3 pale = vec3(0.56, 0.53, 0.485) * (0.86 + 0.2 * clump);
		c = mix(c, pale, max(white(at), smoothstep(socks + 0.02, socks - 0.02, at.y + 0.05 * clump) * step(0.01, socks)));
		// One white sock behind, a star and a strip on the face, a dark soft nose
		c = mix(c, vec3(0.58, 0.55, 0.51), smoothstep(0.31, 0.27, at.y + 0.03 * clump) * step(0.2, at.z) * step(0.0, at.x) * sock);
		vec2 q = vec2(-at.z - 1.0, at.y - 2.0);
		float along = dot(q, vec2(0.640, -0.768)), out_ = dot(q, vec2(0.768, 0.640));
		float strip = blaze * mix(0.030, 0.010, smoothstep(0.12, 0.24, along)) * smoothstep(0.075, 0.115, along) * smoothstep(0.50, 0.40, along);
		c = mix(c, vec3(0.64, 0.61, 0.56), smoothstep(strip, strip * 0.72, abs(at.x) + 0.012 * (clump - 0.5)) * step(0.0005, strip) * step(0.0, out_) * step(at.z, -0.93));
		float skin = paint.r;
		c = mix(c, vec3(0.040, 0.032, 0.031) * (0.8 + 0.4 * clump), skin * 0.92);
		float hoof = paint.b;
		c = mix(c, vec3(0.070, 0.056, 0.046) * (0.55 + 0.5 * vnoise(vec2((at.x + at.z) * 150.0, at.y * 8.0)) + 0.35 * vnoise(vec2(at.x * 9.0, at.y * 190.0))), hoof);
		c *= mix(0.70 + 0.55 * hair, 1.0, max(hoof, skin * 0.8)) * mix(0.55, 1.0, paint.a);
		AO = mix(0.4, 1.0, paint.a);
		rough = mix(mix(0.44, 0.66, hair), 0.42, max(hoof, skin));
		vec3 tilt = vec3(vnoise(lie * vec2(420.0, 46.0) + 3.0) - 0.5, hair - 0.5, 0.0) * 0.16 * near * (1.0 - max(hoof, skin));
		// The soft skin of the nose is finely wrinkled
		tilt += (vec3(vnoise(at.zy * 330.0), vnoise(at.xy * 330.0), 0.5) - 0.5) * 0.22 * skin * near;
		NORMAL = normalize(NORMAL + tilt);
	} else if (part == 1) {
		// A lock is many hairs side by side, and thins out towards its end
		float along = 1.0 - UV2.y;
		float strand = vnoise(vec2(paint.g * 17.0 + at.z * 60.0, along * 3.0 + at.x * 40.0));
		float fine = vnoise(vec2(paint.g * 44.0 + at.y * 3.0, along * 5.0 + at.z * 30.0));
		c = mix(dark * (0.65 + 1.3 * strand) + coat * 0.16 * fine, vec3(0.50, 0.47, 0.43) * (0.6 + 0.6 * strand), white(at) * step(0.01, pinto)) * mix(0.45, 1.0, paint.a);
		rough = mix(0.36, 0.60, fine);
		ALPHA = step(smoothstep(0.35, 1.0, along) * 0.80 + 0.10, fine * 0.75 + strand * 0.45);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		// Lit like a round bundle, not like a flat ribbon
		NORMAL = normalize(NORMAL + vec3((paint.g - 0.5) * 1.1 + (fine - 0.5) * 0.7, 0.0, 0.0));
	} else if (paint.r < 0.25) {
		// Wool, woven, with two pale stripes along the border
		vec2 w = vec2(at.z * 330.0, (at.y + abs(at.x)) * 330.0);
		float thread = 0.5 + 0.5 * sin(w.x) * sin(w.y);
		float edge = min(abs(at.z + 0.26), abs(at.z - 0.38));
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
	float snow = smoothstep(0.80, 1.0, up) * smoothstep(0.62, 0.80, clump) * 0.30 * float(part != 1) * (1.0 - moving);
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
