// Deer and foxes. The skin is drawn many times over, each time a little further out, and only the hairs are left of it: that is
// the coat. The first layer is the hide itself. Legs swing, knees bend, the neck comes down to graze; beast.gd says when.
// Vertex colours: red ears and tail, green and blue how far down a fore or hind leg, alpha shade.
#include "common.gdshaderinc"
uniform vec3 back : source_color = vec3(0.30, 0.22, 0.16);
uniform vec3 belly : source_color = vec3(0.42, 0.36, 0.29);
uniform vec3 patch : source_color = vec3(0.66, 0.56, 0.42); // the rump of a deer, the throat of a fox
uniform vec3 socks : source_color = vec3(0.17, 0.13, 0.10);
uniform float size = 1.0;       // height of the back, metres
uniform float hair = 0.022;     // how long it is
uniform float fox = 0.0;
uniform float strand = 1.0;     // how thick one hair is, for animals that are drawn larger than they are modelled
uniform float skull = 1.0;      // how large the head of a fox or wolf is
uniform float wolfish = 0.0;    // a round pupil and a small eye
uniform float horn = 0.0;       // antlers: no hair, and the same movement
uniform vec4 neck = vec4(1.10, 0.42, 0.34, 0.0); // where it bends: height, how far forward, over what length
uniform vec4 legs = vec4(0.92, 0.32, 0.50, 0.0); // height of shoulder and hip, how far before and behind the middle
uniform vec3 eye = vec3(0.058, 1.572, 0.785);
instance uniform float layers = 14.0;
instance uniform float first = 0.0;  // 1 for the hairs, 0 for the hide
instance uniform float beat = 0.0;
instance uniform float pace = 0.0;   // 0 stands, 1 walks, 2 runs
instance uniform float graze = 0.0;  // 0 head up, 1 down in the snow
instance uniform float snow = 0.0;   // what has settled on the back
instance uniform float sit = 0.0;    // 1: a dog that has sat down
instance uniform float wag = 0.0;
instance uniform float flayed = 0.0; // how far the hide has come off, from the haunch to the neck
varying vec3 at;
varying float shell;
varying float near_face;
varying vec3 bend_y;
varying vec3 bend_z;
varying float up;
varying vec4 paint;

mat2 turn(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

void leg(inout vec3 v, float w, float z, float swing, float fold, float knee) {
	if (w <= 0.0) return;
	float y = legs.x;
	// first the shank round the knee, then all of it round the shoulder
	float low = smoothstep(knee + 0.05 * size, knee - 0.05 * size, v.y);
	vec2 k = vec2(v.z - z, v.y - knee);
	v.zy = mix(v.zy, turn(fold) * k + vec2(z, knee), low);
	v.zy = mix(v.zy, turn(swing) * (v.zy - vec2(z, y)) + vec2(z, y), smoothstep(0.0, 0.7, w));
}

void vertex() {
	at = VERTEX;
	up = NORMAL.y; // of the standing animal: what lies on its side is not snowed under at once
	paint = COLOR;
	bend_y = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	bend_z = -(MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	shell = (float(INSTANCE_ID) + first) / layers * step(0.5, first);
	vec3 v = VERTEX;
	// Hair lies back and down, longer on neck and belly, short on face and legs
	float shin = max(COLOR.g, COLOR.b), face = smoothstep(neck.y + neck.z * 0.85, neck.y + neck.z * 1.25, -v.z);
	near_face = max(face, COLOR.r * step(v.z, 0.0));
	float long_ = hair * mix(1.0, mix(0.22, 0.13, near_face), max(smoothstep(0.35, 0.8, shin), smoothstep(0.0, 0.3, near_face))) * (1.0 + 0.6 * fox * COLOR.r * step(0.0, v.z)) * (1.0 - horn);
	vec3 lie = normalize(NORMAL + vec3(0.0, -0.45, 0.85) * shell);
	v += lie * long_ * shell;
	float run = smoothstep(1.0, 2.0, pace), walk = min(pace, 1.0);
	float side = v.x > 0.0 ? 0.0 : PI;
	// Walking the legs go in turn; running they gather in pairs, first the hind, then the fore
	float fa = beat + mix(side, 0.45 * side / PI, run), ha = beat + mix(side + PI * 0.5, 2.5 + 0.35 * side / PI, run);
	if (sit > 0.0) v.zy = turn(1.35 * sit * smoothstep(0.27, 0.36, v.z) * step(COLOR.b, 0.05)) * (v.zy - vec2(0.29, 0.36)) + vec2(0.29, 0.36); // the tail lies behind him
	leg(v, COLOR.g, -legs.y, sin(fa) * mix(0.34, 0.85, run) * walk, -max(cos(fa), 0.0) * mix(0.7, 1.7, run) * walk, 0.50 * legs.x / 0.92);
	leg(v, COLOR.b, legs.z + 0.10 * size, sin(ha) * mix(0.32, 0.90, run) * walk - 0.45 * sit, max(cos(ha), 0.0) * mix(0.5, 1.2, run) * walk - 0.32 * sit, 0.52 * legs.x / 0.92);
	// The trunk rocks in the gallop
	v.y += (sin(beat + 1.2) * 0.055 * run + sin(beat * 2.0) * 0.012 * walk) * size;
	v.yz = turn(sin(beat + 0.3) * 0.075 * run) * (v.yz - vec2(size, 0.0)) + vec2(size, 0.0);
	// The neck bends down along its length
	float n = smoothstep(0.0, 1.0, (-VERTEX.z - neck.y + (VERTEX.y - neck.x) * 0.55) / neck.z) * (1.0 - smoothstep(0.02, 0.10, shin));
	float down = graze * 1.5 + 0.42 * sit + (sin(beat) * 0.10 * run + sin(beat * 2.0) * 0.045 * walk);
	vec2 p = v.zy - vec2(-neck.y, neck.x);
	v.zy = turn(down * n) * p + vec2(-neck.y, neck.x);
	v.x += sin(TIME * 2.3 + size) * 0.012 * COLOR.r * size;
	v.x += sin(TIME * 13.0) * 0.55 * wag * max(VERTEX.z - 0.29, 0.0);
	VERTEX = v;
	NORMAL.zy = turn(down * n) * NORMAL.zy;
	if (sit > 0.0) {
		float trunk = sit * (1.0 - smoothstep(0.0, 0.7, COLOR.g));
		VERTEX.zy = turn(-0.68 * trunk) * (VERTEX.zy - vec2(-legs.y, legs.x)) + vec2(-legs.y, legs.x);
		VERTEX.y = max(VERTEX.y, 0.004);
		NORMAL.zy = turn(-0.68 * trunk) * NORMAL.zy;
	}
}

void fragment() {
	vec3 q = at / size;
	float cell = 1.0 / (strand * mix(0.0034, 0.0024, fox) * (near_face > 0.5 ? 0.42 : 1.0));
	// Strands stand on a grid laid along the body, so that they are longer than wide
	vec3 g = vec3(at.x, at.y, at.z * 0.45) * cell;
	vec2 grid = vec2(g.z + g.x * 0.31, g.y + g.x * 0.77);
	// No two rows run straight, and no hair stands in the middle of its square
	grid += (vec2(vnoise(grid * 0.11), vnoise(grid * 0.11 + 40.0)) - 0.5) * 9.0 + (vec2(vnoise(grid * 0.43 + 7.0), vnoise(grid * 0.43 + 80.0)) - 0.5) * 2.4;
	vec2 id = floor(grid), f = fract(grid) - 0.5 + (vec2(hash12(id + 11.0), hash12(id + 23.0)) - 0.5) * 0.55;
	float tall = hash12(id + 3.0) * 0.55 + 0.45, wide = 0.62 * (1.0 - shell / tall);
	float shin = max(paint.g, paint.b);
	if (horn < 0.5 && shell > 0.01 && (shell > tall || length(f) > wide)) discard;
	float clump = fbm(vec2(at.z * 7.0, at.y * 5.0 + at.x * 3.0));
	// Head and feet keep theirs, and the edge of a cut is never straight
	float cut = 0.0, rim = 0.0;
	if (flayed > 0.0 && horn < 0.5) {
		float way = at.z / size - mix(0.72, -neck.y / size - 0.10, flayed) + (clump - 0.5) * 0.16;
		cut = smoothstep(-0.012, 0.012, way) * step(shin, 0.62 + 0.1 * clump) * (1.0 - step(0.3, near_face));
		rim = cut * smoothstep(0.045, 0.015, way);
		if (cut > 0.5 && shell > 0.01) discard;
	}
	float low = smoothstep(0.92, 0.72, q.y + 0.05 * clump) * (1.0 - smoothstep(0.02, 0.2, shin));
	vec3 c = mix(back, belly, low * 0.8);
	c *= 0.72 + 0.5 * clump;
	float ridge = smoothstep(0.045, 0.0, abs(at.x)) * smoothstep(1.02, 1.12, q.y);
	c *= 1.0 - 0.35 * ridge * (1.0 - fox);
	float white = mix(smoothstep(0.52, 0.64, at.z) * smoothstep(0.88, 0.98, q.y) * smoothstep(1.17, 1.08, q.y), // a deer's rump
		max(smoothstep(0.03, -0.02, (q.y - 1.16) + (at.z + 0.30) * 0.55) * smoothstep(-0.12, -0.24, at.z), smoothstep(0.66, 0.72, at.z)) * (1.0 - smoothstep(0.1, 0.3, shin)), fox); // a fox's throat and brush
	c = mix(c, patch, white * (0.75 + 0.25 * clump));
	c = mix(c, socks * (0.8 + 0.4 * clump), smoothstep(0.55, 0.85, shin));
	// The head, measured from the eye: how far towards the nose, how far above the line that runs there
	float reach = -at.z - eye.z, long_head = mix(0.310, 0.111 * skull, fox), h = at.y - (eye.y - reach * mix(0.50, 0.27, fox));
	float scale = long_head / 0.310;
	float nose = smoothstep(mix(0.925, 0.975, fox), mix(0.965, 0.995, fox), reach / long_head) * smoothstep(mix(-0.030, -0.040, fox), mix(-0.018, -0.034, fox), h / scale);
	vec3 off = (at - vec3(sign(at.x) * eye.x, eye.y, -eye.z)) / mix(1.30, mix(0.46, 0.37, wolfish), fox);
	float round_ = length(off * vec3(0.45, 1.35, 1.0)), ball = smoothstep(0.0165, 0.0145, round_) * step(-0.05, reach);
	float muzzle = smoothstep(0.05, 0.22, reach / scale) * (1.0 - horn);
	float under = smoothstep(0.004, -0.010, (h + 0.052 * scale) / scale) * smoothstep(-0.10, 0.02, reach / scale) * (1.0 - horn);
	c = mix(c, mix(belly * 1.2, patch, fox), under * 0.85);
	c = mix(c, patch, fox * muzzle * smoothstep(-0.018, -0.034, h / scale));                       // a fox's white lip
	c *= 1.0 - (1.0 - fox) * 0.38 * muzzle * smoothstep(-0.03, 0.02, h / scale);                       // the dark bridge of a deer's nose
	c = mix(c, patch * 0.8, (1.0 - fox) * smoothstep(0.80, 0.90, reach / long_head) * 0.4); // the pale ring behind it
	c = mix(c, belly, (1.0 - fox) * (1.0 - horn) * smoothstep(0.040, 0.022, round_) * 0.45);
	c *= 1.0 - 0.75 * smoothstep(0.025, 0.018, round_); // lids
	c *= 1.0 - 0.65 * smoothstep(0.0035, 0.001, abs(h + 0.062 * scale + 0.10 * max(0.16 * scale - reach, 0.0))) * smoothstep(0.42, 0.55, reach / long_head); // the mouth
	// Ears: pale and thin-haired within, dark along the rim
	float ear = paint.r * step(at.z, 0.0) * (1.0 - horn);
	c = mix(c, belly * 0.95, step(0.01, ear) * smoothstep(0.75, 0.45, paint.a) * 0.8);
	c = mix(c, socks, smoothstep(0.72, 0.95, ear) * mix(0.5, 0.85, fox));
	vec3 iris = mix(vec3(0.012, 0.006, 0.004), vec3(0.34, 0.17, 0.03), fox) * smoothstep(0.0150, 0.0100, round_);
	iris *= mix(1.0, smoothstep(0.002, 0.0045, length(off.yz * vec2(mix(0.35, 0.72, wolfish), 1.0 - 0.28 * wolfish))), fox);
	c = mix(c, vec3(0.014), nose);
	c = mix(c, iris, ball);
	// Deep between the hairs it is dark
	float depth = mix(0.36, 1.0, smoothstep(0.0, 0.75, shell / tall));
	float bare = max(max(nose, ball), horn);
	c *= mix(depth, 1.0, max(bare, smoothstep(0.6, 0.9, shin) * 0.8)) * mix(0.62, 1.0, paint.a);
	if (horn > 0.5) {
		float rough = fbm(vec2(at.x * 60.0 + at.z * 45.0, at.y * 14.0));
		c = mix(vec3(0.085, 0.055, 0.032), vec3(0.42, 0.34, 0.24), smoothstep(0.35, 0.8, rough) * 0.45 + smoothstep(2.35, 2.62, at.y) * 0.6);
	}
	// Bare: dark muscle under a pale, wet skin
	float grain = vnoise(vec2(at.z * 26.0 + at.y * 9.0, (at.y - at.x) * 150.0)), film = fbm(vec2(at.z * 11.0 + 5.0, at.y * 15.0 + at.x * 9.0));
	c = mix(c, mix(mix(vec3(0.050, 0.006, 0.005), vec3(0.105, 0.014, 0.011), grain), vec3(0.26, 0.17, 0.14), max(smoothstep(0.55, 0.80, film) * 0.40, rim * 0.8)), cut);
	float white_ = (1.0 - cut) * snow * smoothstep(0.72, 1.0, up) * 0.75 * smoothstep(0.55, 0.85, clump + shell * 0.30) * (1.0 - bare) * (1.0 - smoothstep(0.0, 0.25, near_face)); // breath keeps the face free of it
	ALBEDO = mix(c, vec3(0.62, 0.66, 0.72), white_);
	ROUGHNESS = mix(mix(mix(0.82, 0.55, horn), 0.34, nose), 0.06, ball);
	SPECULAR = mix(0.35, 0.28, ball);
	// The ball of the eye stands out of the flat skin
	NORMAL = normalize(NORMAL + ball * (off.y * bend_y - off.z * bend_z) * 55.0);
	ROUGHNESS = mix(ROUGHNESS, 0.30 + 0.25 * film, cut);
	RIM = 0.25 * (1.0 - bare) * (1.0 - cut);
	RIM_TINT = 0.7;
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		if (cut < 0.5) own(c_, rough_, slope_, fire_, at, vec2(at.x + at.z * 0.7, at.y + at.z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
