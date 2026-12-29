// Stone, wood, plaster, scanned props: textured, with snow settling on whatever faces the sky.
#include "common.gdshaderinc"
#include "band.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform float metal = 0.0;
uniform float metal_map = 0.0;
uniform float rough = 1.0;
uniform float normal_depth = 1.0;
uniform float snow = 0.0;
uniform float relief = 0.0; // how deep the joints lie, in metres: near by the stones stand out of the wall
uniform float wall = 0.0; // 1 for old masonry and plaster
uniform float worn = 0.0; // 1 for paved ground: trodden, stained, wet in the hollows
uniform vec2 blocks = vec2(0.0); // length and height in metres of cut stones laid in courses
varying vec3 wpos;
#ifdef SCAN
varying vec3 spot; // the place on the thing itself
#endif

void vertex() {
#ifdef SCAN
	spot = VERTEX;
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV *= uv_scale;
	if (band.y < 100000.0 || band.x > 0.0) {
		ring = ringed(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
		if (ring.x >= 1.0 || ring.y <= 0.0) VERTEX = vec3(0.0);
	}
}

void fragment() {
#ifdef NEAR_FADE
	// Timber the camera passes under must not fill the picture: within arm's length of the lens it dissolves
	if (!IN_SHADOW_PASS && smoothstep(0.55, 1.35, -VERTEX.z) < fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) discard;
#endif
	vec2 uv = UV, dx = dFdx(UV), dy = dFdy(UV), lip = vec2(0.0);
	float joint = 0.0, each = 1.0;
	if (blocks.x > 0.0) {
		// Every stone is cut from another place of the picture, and the mortar between them lies deeper
		vec2 m = UV / uv_scale, c = m / blocks;
		float row = floor(c.y);
		c.x += 0.5 * mod(row, 2.0) + 0.3 * hash12(vec2(row, 3.7));
		vec2 id = floor(c), f = c - id, e = min(f, 1.0 - f) * blocks;
		float px = length(fwidth(m)), seen = clamp(0.022 / px, 0.0, 1.0);
		joint = (1.0 - smoothstep(0.004, 0.011 + px, min(e.x, e.y))) * seen;
		lip = sign(f - 0.5) * (1.0 - smoothstep(vec2(0.006), vec2(0.028), e)) * seen * vec2(1.0, 1.0);
		each = 0.72 + 0.50 * hash12(id + 17.3);
		uv += vec2(hash12(id), hash12(id + 5.1)) * 7.0;
	}
	if (relief > 0.0 && VERTEX.z > -11.0) {
		// The eye goes down into the picture of heights until it meets a stone
		vec3 v = vec3(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
		vec2 go = -v.xy / max(v.z, 0.25) * relief * uv_scale * smoothstep(11.0, 6.0, -VERTEX.z) / 10.0;
		float deep = 0.0, was = 0.0, now = 1.0 - textureGrad(orm_tex, uv, dx, dy).b;
		for (int i = 0; i < 10 && deep < now; i++) {
			was = now - deep;
			uv += go;
			deep += 0.1;
			now = 1.0 - textureGrad(orm_tex, uv, dx, dy).b;
		}
		if (deep > 0.0) uv -= go * clamp((deep - now) / max(deep - now + was, 0.001), 0.0, 1.0);
	}
	vec3 a = textureGrad(albedo_tex, uv, dx, dy).rgb * tint.rgb * each;
	vec3 orm = textureGrad(orm_tex, uv, dx, dy).rgb;
	vec3 nm = textureGrad(normal_tex, uv, dx, dy).xyz;
	nm.xy = (nm.xy * 2.0 - 1.0) * normal_depth + lip * mix(0.5, 0.25, worn);
	a *= 1.0 - 0.62 * joint;
	orm.g = mix(orm.g, 1.0, joint);
	float metal_ = max(metal, metal_map * orm.b);
#ifdef OWN
	// What makes this stuff itself. Far away nobody sees it, and it costs nothing there
	float seen_ = smoothstep(70.0, 45.0, -VERTEX.z);
	if (seen_ > 0.0) {
		vec3 a2 = a, o2 = orm;
		vec2 n2 = nm.xy;
		float m2 = metal_;
#ifdef SCAN
		own(a2, n2, o2, m2, UV, spot, clamp(1.6 + VERTEX.z * 0.25, 0.0, 1.0));
		m2 = max(metal, metal_map * o2.b);
#else
		own(a2, n2, o2, m2, UV / uv_scale, wpos, clamp(1.6 + VERTEX.z * 0.25, 0.0, 1.0));
#endif
		a = mix(a, max(a2, vec3(0.0)), seen_);
		orm = mix(orm, o2, seen_);
		nm.xy = mix(nm.xy, n2, seen_);
		metal_ = mix(metal_, m2, seen_);
	}
#endif
	vec3 vn = normalize(NORMAL + TANGENT * nm.x + BINORMAL * nm.y);
	float macro = 0.82 + 0.36 * fbm(wpos.xz * 0.35 + wpos.y * 0.41);
	a *= macro;
	float pool = 0.0, gloss = 0.4;
	if (wall > 0.0) {
		// Walls: courses laid by different hands, water that ran down them for centuries, soot and damp
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		float side = 1.0 - smoothstep(0.35, 0.6, abs(wn.y));
		vec2 q = vec2(dot(wpos.xz, normalize(vec2(-wn.z, wn.x) + vec2(0.0001))), wpos.y);
		vec2 u2 = UV * 0.31 + 0.37;
		vec3 b = texture(albedo_tex, u2).rgb;
		a *= mix(vec3(1.0), b / max(textureLod(albedo_tex, u2, 9.0).rgb, vec3(0.02)), 0.35 * wall);
		a *= mix(1.0, 0.52 + 0.96 * fbm(q * vec2(0.17, 0.23) + 5.0), wall);
		float run = smoothstep(0.50, 0.74, fbm(vec2(q.x * 1.5, q.y * 0.10 + 3.0)) * 0.75 + fbm(q * 0.31 + 9.0) * 0.25) * side * wall;
		a *= mix(vec3(1.0), vec3(0.50, 0.52, 0.48), run);
		orm.g *= 1.0 - 0.38 * run;
		float lime = smoothstep(0.60, 0.72, fbm(q * vec2(0.8, 0.5) + 21.0)) * side * wall;
		a = mix(a, vec3(dot(a, vec3(0.4))) * 1.25, lime * 0.5);
	}
	if (worn > 0.0) {
		// A second, turned and larger copy hides the repeat of the first
		vec2 u2 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * UV * 0.37;
		vec3 b = texture(albedo_tex, u2).rgb * tint.rgb;
		a *= mix(vec3(1.0), b / max(textureLod(albedo_tex, u2, 9.0).rgb * tint.rgb, vec3(0.02)), 0.45 * worn);
		float big = fbm(wpos.xz * 0.13 + 3.0), mid = fbm(wpos.xz * 0.62 + 11.0);
		a *= mix(1.0, 0.55 + 0.9 * big, worn);
		a = mix(a, vec3(dot(a, vec3(0.33))) * vec3(0.62, 0.58, 0.52), worn * smoothstep(0.50, 0.70, mid) * 0.7);
		pool = (1.0 - joint) * worn * smoothstep(0.50, 0.56, big * 0.7 + mid * 0.3 + (0.6 - dot(a, vec3(0.8))) * 0.10) * smoothstep(0.9, 0.99, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		float damp = worn * smoothstep(0.42, 0.54, big * 0.7 + mid * 0.3);
		a *= 1.0 - 0.45 * damp;
		orm.g *= 1.0 - 0.35 * damp;
		vn = normalize(mix(vn, NORMAL, pool * 0.93));
	}
	float up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).y;
	float s = snow * smoothstep(0.52, 0.72, up + (fbm(wpos.xz * 2.3 + wpos.y) - 0.5) * 0.45);
	// a little frost clings to edges and rough patches
	float frost = snow * 0.22 * smoothstep(0.5, 0.8, fbm(wpos.xz * 3.1 + wpos.y * 2.7)) * smoothstep(-0.2, 0.4, up);
	s = max(s, frost);
	vec3 sn = texture(snow_n, wpos.xz * 0.5).xyz * 2.0 - 1.0;
	ALBEDO = mix(a, vec3(0.68, 0.71, 0.76), s);
	ROUGHNESS = mix(clamp(orm.g * rough, 0.04, 1.0), 0.72, s);
	ROUGHNESS = mix(ROUGHNESS, 0.20, pool * (1.0 - s));
	gloss = mix(0.4, 0.22, pool);
	METALLIC = mix(metal_, 0.0, s);
	AO = mix(orm.r, 1.0, s * 0.7);
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = gloss;
	NORMAL = normalize(mix(vn, normalize(NORMAL + (VIEW_MATRIX * vec4(sn.x, 0.0, sn.y, 0.0)).xyz * 0.35), s));
}
