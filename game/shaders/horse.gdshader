shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// The horses of the Wild Hunt: a gallop with bending knees, mane and tail torn by the wind, the hide going to smoke at the back.
// Vertex colours: red how loosely it hangs, green the fore legs, blue the hind legs, alpha the shade.
#include "common.gdshaderinc"
uniform vec3 coat : source_color = vec3(0.030, 0.032, 0.038);
uniform vec3 cold : source_color = vec3(0.30, 0.48, 0.78);
instance uniform float moving = 0.0;
instance uniform float beat = 0.0; // the phase of the gallop
instance uniform float fade = 0.0; // 1: only smoke
varying vec3 at;
varying float loose;

vec3 about_x(vec3 p, float y, float z, float a) {
	vec2 q = vec2(p.y - y, p.z - z);
	return vec3(p.x, y + q.x * cos(a) - q.y * sin(a), z + q.x * sin(a) + q.y * cos(a));
}

void vertex() {
	at = VERTEX;
	loose = COLOR.r;
	vec3 p = VERTEX;
	float side = step(0.0, p.x);
	if (COLOR.g > 0.0) {
		float ph = beat + side * 0.75;
		float knee = smoothstep(0.66, 0.50, p.y);
		// Lifted, the foreleg folds; reaching, it is straight
		p = about_x(p, 0.55, -0.525, knee * (0.35 + max(cos(ph), 0.0) * 1.25) * moving);
		p = about_x(p, 1.12, -0.49, COLOR.g * (sin(ph) * -0.72 - 0.12) * moving);
	}
	if (COLOR.b > 0.0) {
		float ph = beat + 2.6 + side * 0.65;
		float hock = smoothstep(0.70, 0.54, p.y);
		p = about_x(p, 0.60, 0.70, -hock * (0.1 + max(cos(ph), 0.0) * 0.85) * moving);
		p = about_x(p, 1.12, 0.58, COLOR.b * (sin(ph) * -0.66 + 0.05) * moving);
	}
	// The body rocks, the neck answers, and everything loose streams behind
	float rock = sin(beat + 0.6) * 0.075 * moving;
	p = about_x(p, 1.15, 0.0, rock);
	float neck = smoothstep(-0.45, -0.95, at.z) * step(COLOR.g + COLOR.b, 0.01);
	p = about_x(p, 1.35, -0.50, neck * (-sin(beat + 0.9) * 0.16 + 0.22) * moving);
	p.y += (sin(beat + 2.0) * 0.10 + 0.05) * moving;
	float wave = sin(beat * 1.3 + at.y * 7.0 + at.x * 21.0) * 0.5 + sin(TIME * 7.3 + at.y * 11.0) * 0.5;
	p.z += loose * moving * 0.36 + loose * wave * 0.05;
	p.y += loose * moving * (0.26 + wave * 0.07);
	p.x += loose * wave * 0.045;
	VERTEX = p;
}

void fragment() {
	float hair = vnoise(vec2(at.x * 90.0 + at.y * 60.0, at.z * 26.0)) * 0.6 + vnoise(vec2(at.x * 260.0 + at.y * 190.0, at.z * 80.0)) * 0.4;
	float rib = smoothstep(0.0, 0.30, at.z + 0.30) * smoothstep(0.35, 0.0, at.z);
	ALBEDO = mix(coat, vec3(0.10, 0.11, 0.13), loose * 0.35) * (0.55 + 0.75 * hair) * COLOR.a * (1.0 + rib * 0.4);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// Eyes and breath burn cold
	float eye = smoothstep(0.022, 0.012, length(vec2(at.z + 1.146, at.y - 1.902))) * step(0.05, abs(at.x));
	EMISSION = cold * (rim * 0.10 * COLOR.a + eye * 9.0) + cold * fade * 0.12;
	ROUGHNESS = mix(0.52, 0.82, hair);
	SPECULAR = 0.45;
	// Rump, tail and hooves are only half there
	float ragged = vnoise(vec2(at.z * 17.0 + TIME * 1.7, at.y * 15.0 - TIME * 0.6)) * 0.6 + vnoise(vec2(at.x * 60.0 + at.z * 47.0, at.y * 52.0)) * 0.4;
	float gone = max(smoothstep(0.45, 1.25, at.z) * 0.50, smoothstep(0.30, 0.0, at.y) * 0.45) + loose * 0.30 + fade * 1.1;
	ALPHA = step(gone, ragged + 0.12);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
