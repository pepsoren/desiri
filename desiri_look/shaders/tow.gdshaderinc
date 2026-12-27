// A cloth pulled behind an airship waves: more the further it is behind its pole, and the waves run to its end.
uniform float pole = 0.0; // metres from the point it swings round to its front pole

vec3 towed(vec3 v) {
	float d = max(v.z - pole, 0.0);
	float a = d / 24.0;
	return v + vec3(0.6 * a * sin(d * 0.35 - TIME * 1.7), 0.2 * a * sin(d * 0.28 - TIME * 1.25 + 1.0), 0.0);
}
