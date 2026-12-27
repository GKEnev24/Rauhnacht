shader_type spatial;
// A dog's eye: a round pupil, an iris of dark amber with fine rays, a darker ring round it, the shadow of the upper lid, and wet over all.
varying float ring; // from where he looks to the edge of the eye
varying vec3 at;

void vertex() {
	ring = 1.0 - CUSTOM0.y;
	at = vec3(abs(CUSTOM0.x), 1.0 - UV2.y, UV2.x);
}

void fragment() {
	vec3 q = at - vec3(0.0636, 0.747, 0.5754);
	float turn = atan(q.y, q.z * 0.8 - q.x * 0.6), rays = sin(turn * 23.0) * 0.5 + sin(turn * 41.0 + 1.3) * 0.5;
	vec3 iris = mix(vec3(0.062, 0.026, 0.010), vec3(0.030, 0.012, 0.005), smoothstep(0.12, 0.24, ring)) * (0.85 + 0.25 * rays);
	vec3 c = mix(vec3(0.002), iris, smoothstep(0.076, 0.096, ring));
	c = mix(c, vec3(0.010, 0.006, 0.005), smoothstep(0.225, 0.265, ring)); // the rim of the iris
	c = mix(c, vec3(0.055, 0.045, 0.040), smoothstep(0.300, 0.330, ring)); // a sliver of white, in the corner only
	c *= smoothstep(0.0068, 0.0015, q.y);
	ALBEDO = c;
	ROUGHNESS = 0.05;
	SPECULAR = 0.55;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
