shader_type spatial;
// A horse's eye: a dark brown iris round a pupil that lies across, bluish at its edge, and a wet skin over all of it.
varying float ring; // from the front of the eye to its back

void vertex() {
	ring = 1.0 - CUSTOM0.y;
}

void fragment() {
	vec3 c = mix(vec3(0.004), vec3(0.012, 0.007, 0.005), smoothstep(0.10, 0.20, ring));
	c = mix(c, vec3(0.012, 0.012, 0.014), smoothstep(0.30, 0.40, ring));
	ALBEDO = c;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
}
