shader_type spatial;
// Only the look of the whip, nothing here affects aiming or damage. Every strand starts out as a straight tube, and
// this bends it along the curve hand -> bend -> tip and braids it with the others.

// Set by Whip.gd every frame
uniform vec3 bend;
uniform vec3 tip;
uniform float grow; // 0 = all in the hand, 1 = full length

// Set in the inspector
uniform vec4 color : source_color;
uniform float thickness = 0.012; // of one strand
uniform float twist = 16.0;
uniform float bulge_count = 9.0;

varying float brightness;

void vertex() {
	float along = VERTEX.y + 0.5; // 0 = hand, 1 = tip
	float strand = float(INSTANCE_ID);

	// Point on the curve, and the two directions pointing sideways out of it
	float t = along * grow;
	vec3 center = mix(mix(vec3(0.0), bend, t), mix(bend, tip, t), t);
	vec3 forward = normalize(mix(bend, tip - bend, t));
	vec3 out1 = normalize(cross(bend, tip));
	vec3 out2 = cross(out1, forward);

	// Move each strand off the center, a third of a turn apart
	float angle = along * twist + strand * TAU / 3.0;
	center += (out1 * cos(angle) + out2 * sin(angle)) * thickness * 1.7 * (1.0 - 0.6 * along);

	// Knotty bulges, and thinner towards the tip
	float bulge = pow(max(sin(along * bulge_count * TAU + strand * 2.0), 0.0), 2.0);
	float radius = thickness * (1.0 - 0.7 * along) * (1.0 + 0.45 * bulge);

	NORMAL = out1 * VERTEX.x + out2 * VERTEX.z;
	VERTEX = center + NORMAL * radius;
	brightness = 0.6 + 0.25 * bulge;
}

void fragment() {
	ALBEDO = color.rgb * brightness;
	EMISSION = color.rgb * 0.35;
	ROUGHNESS = 0.35;
}
